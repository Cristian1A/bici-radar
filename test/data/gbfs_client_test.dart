import 'dart:async';
import 'dart:convert';
import 'dart:io' show HandshakeException;

import 'package:bici_radar/data/gbfs_client.dart';
import 'package:bici_radar/data/network_config.dart';
import 'package:bici_radar/domain/widget_state.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import 'fake_feed.dart';
import 'fixtures.dart';

Matcher failsWith(RefreshFailure f) =>
    throwsA(isA<FeedException>().having((e) => e.failure, 'failure', f));

void main() {
  late FakeFeed feed;
  setUp(() => feed = FakeFeed());

  test('FR-DAT-01 reads the feeds from the discovery document', () async {
    final client = feed.client();
    final feeds = await client.fetchFeeds();
    final infos = await client.fetchStationInformation(feeds);
    final statuses = await client.fetchStationStatus(feeds);
    expect(infos, hasLength(77));
    expect(statuses.stations, hasLength(77));
    expect(statuses.lastUpdated, DateTime.utc(2026, 11, 26, 12, 41, 51));
    expect(feed.feedsRequested, [
      'discovery',
      'station_information',
      'station_status',
    ]);
  });

  test('decodes accented names as UTF-8', () async {
    final client = feed.client();
    final infos = await client.fetchStationInformation(
      await client.fetchFeeds(),
    );
    expect(infos.map((i) => i.name), contains('4 - Malasaña'));
  });

  test('AC-15.1 a connection error is "No connection"', () async {
    feed.failWith = (_) => throw http.ClientException('Failed host lookup');
    await expectLater(
      feed.client().fetchFeeds(),
      failsWith(RefreshFailure.noConnection),
    );
  });

  test('D-044 only HTTP 404 and invalid documents mean "feed moved"', () async {
    Future<FeedException> failure(http.Response r) async {
      feed.failWith = (_) async => r;
      try {
        await feed.client().fetchFeeds();
      } on FeedException catch (e) {
        return e;
      }
      fail('no exception');
    }

    expect((await failure(http.Response('gone', 404))).feedMoved, isTrue);
    expect((await failure(http.Response('<html>', 200))).feedMoved, isTrue);
    expect((await failure(http.Response('{"x": 1}', 200))).feedMoved, isTrue);
    for (final code in [500, 502, 503, 403, 410]) {
      expect((await failure(http.Response('', code))).feedMoved, isFalse);
    }
    feed.failWith = (_) => throw http.ClientException('offline');
    try {
      await feed.client().fetchFeeds();
    } on FeedException catch (e) {
      expect(e.feedMoved, isFalse);
    }
  });

  test('AC-15.2 an HTTP error is "Service unavailable"', () async {
    feed.failWith = (_) async => http.Response('down', 503);
    await expectLater(
      feed.client().fetchFeeds(),
      failsWith(RefreshFailure.serviceUnavailable),
    );
  });

  test('AC-15.2 invalid data is "Service unavailable"', () async {
    final client = feed.client();
    final feeds = await client.fetchFeeds();
    for (final body in ['<html>', '{"data": 1}', '']) {
      feed.statusBody = body;
      await expectLater(
        client.fetchStationStatus(feeds),
        failsWith(RefreshFailure.serviceUnavailable),
        reason: body,
      );
    }
  });

  test(
    'AC-15.2 no answer within the timeout is "Service unavailable"',
    () async {
      final never = Completer<http.Response>();
      feed.failWith = (_) => never.future;
      // D-037 uses 15 s; a short timeout keeps the test fast.
      await expectLater(
        feed.client(timeout: const Duration(milliseconds: 50)).fetchFeeds(),
        failsWith(RefreshFailure.serviceUnavailable),
      );
    },
  );

  test(
    'Q-026 a TLS failure (e.g. captive portal) is "No connection"',
    () async {
      feed.failWith = (_) =>
          throw const HandshakeException('CERTIFICATE_VERIFY_FAILED');
      await expectLater(
        feed.client().fetchFeeds(),
        failsWith(RefreshFailure.noConnection),
      );
    },
  );

  test('AC-15.2 an empty 200 response is "Service unavailable"', () async {
    final client = feed.client();
    final feeds = await client.fetchFeeds();
    feed.statusBody = '   ';
    await expectLater(
      client.fetchStationStatus(feeds),
      failsWith(RefreshFailure.serviceUnavailable),
    );
  });

  test('AC-17.4 a redirect to a non-HTTPS URL is refused', () async {
    final client = GbfsClient(
      network: bicimad,
      httpClient: _RedirectingClient(Uri.parse('http://example.org/gbfs.json')),
    );
    await expectLater(
      client.fetchFeeds(),
      failsWith(RefreshFailure.serviceUnavailable),
    );
  });

  test('an HTTPS redirect is followed', () async {
    final client = GbfsClient(
      network: bicimad,
      httpClient: _RedirectingClient(
        Uri.parse(
          'https://madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json',
        ),
      ),
    );
    final feeds = await client.fetchFeeds();
    expect(feeds.stationStatus.scheme, 'https');
  });

  test('a timed-out request is aborted, not left downloading', () async {
    final hanging = _HangingClient();
    final client = GbfsClient(
      network: bicimad,
      httpClient: hanging,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(
      client.fetchFeeds(),
      failsWith(RefreshFailure.serviceUnavailable),
    );
    await expectLater(hanging.aborted, completes);
  });

  test('the default timeout is 15 s (D-037)', () {
    expect(feed.client().timeout, const Duration(seconds: 15));
  });
}

/// Answers every request with the discovery fixture, as if it had been
/// redirected to [finalUrl].
class _RedirectingClient extends http.BaseClient {
  _RedirectingClient(this.finalUrl);

  final Uri finalUrl;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      _ResponseWithUrl(
        http.ByteStream.fromBytes(utf8.encode(fixtureText('gbfs.json'))),
        200,
        url: finalUrl,
      );
}

class _ResponseWithUrl extends http.StreamedResponse
    implements http.BaseResponseWithUrl {
  _ResponseWithUrl(super.stream, super.statusCode, {required this.url});

  @override
  final Uri url;
}

/// Never answers; records whether the request was aborted.
class _HangingClient extends http.BaseClient {
  final Completer<void> _aborted = Completer<void>();

  Future<void> get aborted => _aborted.future;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request case http.Abortable(:final abortTrigger?)) {
      abortTrigger.then((_) => _aborted.complete());
    }
    return Completer<http.StreamedResponse>().future;
  }
}
