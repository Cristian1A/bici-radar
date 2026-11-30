import 'dart:async';
import 'dart:convert';

import 'package:bici_radar/data/gbfs_client.dart';
import 'package:bici_radar/data/network_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures.dart';

/// A fake BiciMAD server serving the real fixtures. Records every request so
/// tests can check what was downloaded (NFR-DATA-01) and that no request
/// carries the user's location (NFR-PRIV-01).
class FakeFeed {
  final List<Uri> requests = [];

  /// When set, every request fails this way instead of answering.
  Future<http.Response> Function(http.Request)? failWith;

  /// Overrides the body of `station_status`.
  String? statusBody;

  final Map<String, FeedGate> _gates = {};

  /// Scripted answers by feed name (`discovery`, `station_status`…): each
  /// request to that feed takes the next one; then the fixtures answer.
  final Map<String, List<http.Response>> next = {};

  /// Overrides the discovery body (e.g. feeds moved to other URLs).
  String? discoveryBody;

  /// Holds the next request for [feed] (`discovery`, `station_status`…)
  /// until [FeedGate.release], to interleave concurrent refreshes in tests.
  /// [failWith] is checked after the release, so a held request can still
  /// be made to fail.
  FeedGate hold(String feed) => _gates[feed] = FeedGate();

  late final http.Client httpClient = MockClient((request) async {
    requests.add(request.url);
    if (_gates.remove(_feedName(request.url)) case final gate?) {
      gate._arrived.complete();
      await gate._open.future;
    }
    if (failWith case final f?) return f(request);
    if (next[_feedName(request.url)] case final queue? when queue.isNotEmpty) {
      return queue.removeAt(0);
    }
    final path = request.url.path;
    if (request.url == bicimad.discoveryUrl) {
      return _json(discoveryBody ?? fixtureText('gbfs.json'));
    }
    if (path.endsWith('/station_information')) {
      return _json(fixtureText('station_information.json'));
    }
    if (path.endsWith('/station_status')) {
      return _json(statusBody ?? fixtureText('station_status.json'));
    }
    return http.Response('not found', 404);
  });

  GbfsClient client({Duration timeout = const Duration(seconds: 15)}) =>
      GbfsClient(network: bicimad, httpClient: httpClient, timeout: timeout);

  List<String> get feedsRequested => [for (final u in requests) _feedName(u)];

  static String _feedName(Uri u) =>
      u == bicimad.discoveryUrl ? 'discovery' : u.pathSegments.last;

  static http.Response _json(String body) => http.Response.bytes(
    utf8.encode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
}

/// A request held by [FakeFeed.hold].
class FeedGate {
  final Completer<void> _arrived = Completer<void>();
  final Completer<void> _open = Completer<void>();

  /// Completes when the held request reaches the server.
  Future<void> get arrived => _arrived.future;

  /// Lets the held request continue.
  void release() => _open.complete();
}
