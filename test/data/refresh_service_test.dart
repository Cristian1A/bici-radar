import 'dart:convert';

import 'package:bici_radar/data/gbfs_parser.dart';
import 'package:bici_radar/data/refresh_service.dart';
import 'package:bici_radar/data/snapshot_store.dart';
import 'package:bici_radar/domain/distance.dart';
import 'package:bici_radar/domain/selection.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:bici_radar/domain/widget_state.dart';
import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import 'fake_feed.dart';
import 'fixtures.dart';

const sol = GeoPoint(40.4169, -3.7035);
const farFromStations = GeoPoint(40.47, -3.60);
final t0 = DateTime.utc(2026, 11, 26, 10);

List<String> ids(WidgetData d) => [for (final s in d.snapshot!.stations) s.id];

/// `station_status` fixture with [edit] applied to the raw JSON.
String statusWith(void Function(List<Map<String, Object?>> stations) edit) {
  final doc = fixtureJson('station_status.json')! as Map<String, Object?>;
  final stations = [
    for (final s
        in (doc['data']! as Map<String, Object?>)['stations']! as List<Object?>)
      Map<String, Object?>.of(s! as Map<String, Object?>),
  ];
  edit(stations);
  return jsonEncode({
    ...doc,
    'data': {'stations': stations},
  });
}

void main() {
  late FakeFeed feed;
  late SnapshotStore store;
  late RefreshService service;

  setUp(() {
    feed = FakeFeed();
    store = SnapshotStore(MemoryKeyValueStore(), networkId: 'bicimad');
    service = RefreshService(client: feed.client(), store: store);
  });

  Future<WidgetData> manual({
    int widget = 1,
    GeoPoint origin = sol,
    WidgetSize size = WidgetSize.expanded,
    DateTime? now,
  }) => service.manualRefresh(
    widgetId: widget,
    origin: origin,
    size: size,
    now: now ?? t0,
  );

  group('manual refresh', () {
    test('AC-07.1 expanded shows the 3 nearest in-service stations', () async {
      final d = await manual();
      expect(ids(d), ['1406', '2403', '1413']);
      expect(d.snapshot!.fetchedAt, t0);
      expect(d.lastFailure, isNull);
      expect(d.snapshot!.stations.first.distanceMeters, closeTo(431, 1));
    });

    test('AC-06.1 compact shows only the nearest', () async {
      expect(ids(await manual(size: WidgetSize.compact)), ['1406']);
    });

    test('FR-DAT-04 the snapshot is stored', () async {
      await manual(widget: 4);
      expect(ids(await store.readWidget(4)), ['1406', '2403', '1413']);
    });

    test('AC-10.2 a new location recomputes the shown set', () async {
      await manual();
      final d = await manual(origin: farFromStations);
      expect(d.snapshot!.stations, isEmpty);
    });

    test('AC-17.1 no request contains the user location', () async {
      await manual();
      for (final u in feed.requests) {
        expect(u.query, isEmpty);
        expect(u.toString(), isNot(contains('40.41')));
        expect(u.toString(), isNot(contains('3.70')));
      }
    });

    test(
      'AC-15.1 a failure keeps the data, its time and adds the notice',
      () async {
        await manual();
        feed.failWith = (_) => throw http.ClientException('offline');
        final d = await manual(now: t0.add(const Duration(minutes: 20)));
        expect(ids(d), ['1406', '2403', '1413']);
        expect(d.snapshot!.fetchedAt, t0, reason: 'FR-ERR-04');
        expect(d.lastFailure, RefreshFailure.noConnection);
        expect(
          (await store.readWidget(1)).lastFailure,
          RefreshFailure.noConnection,
        );
      },
    );

    test('AC-15.3 a failure without previous data leads to S8', () async {
      feed.failWith = (_) async => http.Response('down', 503);
      final d = await manual();
      expect(d.snapshot, isNull);
      final state = resolveWidgetState(
        permission: LocationPermission.precise,
        refreshing: false,
        snapshot: d.snapshot,
        lastFailure: d.lastFailure,
        now: t0,
      );
      expect(state, isA<ErrorWithoutDataState>());
    });

    test('a later success clears the notice', () async {
      feed.failWith = (_) async => http.Response('down', 503);
      await manual();
      feed.failWith = null;
      expect((await manual()).lastFailure, isNull);
    });
  });

  group('station_information cache (FR-DAT-03, D-033)', () {
    test('downloaded on the first refresh only', () async {
      await manual();
      await manual(now: t0.add(const Duration(hours: 1)));
      expect(
        feed.feedsRequested.where((f) => f == 'station_information'),
        hasLength(1),
      );
    });

    test('downloaded again after more than 24 h', () async {
      await manual();
      await manual(now: t0.add(const Duration(hours: 24)));
      await manual(now: t0.add(const Duration(hours: 24, seconds: 1)));
      expect(
        feed.feedsRequested.where((f) => f == 'station_information'),
        hasLength(2),
      );
    });

    test('downloaded again when an unknown station_id appears', () async {
      await manual();
      feed.statusBody = statusWith(
        (s) => s.add({...s.first, 'station_id': 'new-station'}),
      );
      await manual(now: t0.add(const Duration(minutes: 5)));
      expect(
        feed.feedsRequested.where((f) => f == 'station_information'),
        hasLength(2),
      );
    });

    test('needsStationInfoRefresh boundaries', () {
      final cache = StationInfoCache(
        fetchedAt: t0,
        infos: const [
          StationInfo(id: 'a', name: 'A', location: GeoPoint(0, 0)),
        ],
      );
      bool needs(Duration age, [List<String> ids = const ['a']]) =>
          needsStationInfoRefresh(
            cache: cache,
            statusIds: ids,
            now: t0.add(age),
          );
      expect(needs(const Duration(hours: 24)), isFalse);
      expect(needs(const Duration(hours: 24, seconds: 1)), isTrue);
      expect(needs(Duration.zero, ['a', 'b']), isTrue);
      expect(
        needsStationInfoRefresh(cache: null, statusIds: const [], now: t0),
        isTrue,
      );
    });
  });

  group('automatic refresh (FR-REF-02)', () {
    final t1 = t0.add(const Duration(minutes: 15));

    test('AC-11.5 downloads only station_status', () async {
      await manual();
      feed.requests.clear();
      await service.automaticRefresh(widgetIds: [1], now: t1);
      expect(feed.feedsRequested, ['station_status']);
    });

    test(
      'AC-11.1 AC-11.2 updates availability, keeps the set and distances',
      () async {
        final before = await manual();
        feed.statusBody = statusWith((s) {
          for (final x in s) {
            x['num_bikes_available'] = 0;
          }
        });
        final after = (await service.automaticRefresh(
          widgetIds: [1],
          now: t1,
        ))[1]!;
        expect(ids(after), ids(before));
        expect(
          [for (final s in after.snapshot!.stations) s.distanceMeters],
          [for (final s in before.snapshot!.stations) s.distanceMeters],
        );
        expect(
          after.snapshot!.stations.every((s) => s.availability!.bikes == 0),
          isTrue,
        );
        expect(after.snapshot!.fetchedAt, t1);
      },
    );

    test('AC-11.6 a station going out of service shows Unavailable', () async {
      await manual();
      feed.statusBody = statusWith((s) {
        s.firstWhere((x) => x['station_id'] == '2403')['status'] =
            'NOT_IN_SERVICE';
        s.removeWhere((x) => x['station_id'] == '1413');
      });
      final d = (await service.automaticRefresh(widgetIds: [1], now: t1))[1]!;
      expect(
        [for (final s in d.snapshot!.stations) s.isUnavailable],
        [false, true, true],
      );
    });

    test('one download serves every widget', () async {
      await manual(widget: 1);
      await manual(widget: 2, size: WidgetSize.compact);
      feed.requests.clear();
      final r = await service.automaticRefresh(widgetIds: [1, 2], now: t1);
      expect(feed.feedsRequested, ['station_status']);
      expect(r[2]!.snapshot!.fetchedAt, t1);
    });

    test('widgets without stations download nothing', () async {
      await manual(origin: farFromStations);
      feed.requests.clear();
      await service.automaticRefresh(widgetIds: [1, 99], now: t1);
      expect(feed.requests, isEmpty);
    });

    test('a failure keeps the data and its time, with the notice', () async {
      await manual();
      feed.failWith = (_) async => http.Response('down', 500);
      final d = (await service.automaticRefresh(widgetIds: [1], now: t1))[1]!;
      expect(d.snapshot!.fetchedAt, t0);
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
    });
  });

  // F-07 (audit 2026-11-30): any unexpected failure has a defined outcome
  // and never loses the last good snapshot (FR-ERR-04, Q-026).
  group('unexpected failures', () {
    final t1 = t0.add(const Duration(minutes: 15));

    test('an unexpected exception is "Service unavailable"', () async {
      await manual();
      feed.failWith = (_) => throw const FormatException('unexpected');
      final d = await manual(now: t1);
      expect(ids(d), ['1406', '2403', '1413']);
      expect(d.snapshot!.fetchedAt, t0);
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
    });

    test('an Error is recorded, then rethrown for crash reports', () async {
      await manual();
      feed.failWith = (_) => throw StateError('bug');
      await expectLater(manual(now: t1), throwsStateError);
      final stored = await store.readWidget(1);
      expect(stored.snapshot!.fetchedAt, t0);
      expect(stored.lastFailure, RefreshFailure.serviceUnavailable);
    });

    test('automatic refresh: an unexpected exception keeps the data', () async {
      await manual();
      feed.failWith = (_) => throw const FormatException('unexpected');
      final d = (await service.automaticRefresh(widgetIds: [1], now: t1))[1]!;
      expect(d.snapshot!.fetchedAt, t0);
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
    });

    test('automatic refresh: an Error is recorded, then rethrown', () async {
      await manual();
      feed.failWith = (_) => throw StateError('bug');
      await expectLater(
        service.automaticRefresh(widgetIds: [1], now: t1),
        throwsStateError,
      );
      final stored = await store.readWidget(1);
      expect(stored.snapshot!.fetchedAt, t0);
      expect(stored.lastFailure, RefreshFailure.serviceUnavailable);
    });
  });

  // F-04 (audit 2026-11-30): a refresh started earlier must never overwrite
  // the result of a refresh that finished later (FR-SEL-09, FR-ERR-04).
  group('concurrent refreshes', () {
    const north = GeoPoint(40.4250, -3.7050);
    final t1 = t0.add(const Duration(minutes: 15));
    final t2 = t0.add(const Duration(minutes: 16));

    test(
      'FR-SEL-09 a slower automatic refresh keeps a newer manual set',
      () async {
        await manual();
        final gate = feed.hold('station_status');
        final automatic = service.automaticRefresh(widgetIds: [1], now: t1);
        await gate.arrived;

        final newer = await manual(origin: north, now: t2);
        expect(ids(newer), isNot(['1406', '2403', '1413']));

        gate.release();
        final result = (await automatic)[1]!;
        final stored = await store.readWidget(1);
        expect(ids(stored), ids(newer));
        expect(stored.snapshot!.fetchedAt, t2);
        expect(ids(result), ids(newer), reason: 'returns what is stored');
      },
    );

    test(
      'FR-SEL-09 a slower failed automatic refresh keeps a newer manual set',
      () async {
        await manual();
        final gate = feed.hold('station_status');
        final automatic = service.automaticRefresh(widgetIds: [1], now: t1);
        await gate.arrived;

        final newer = await manual(origin: north, now: t2);
        feed.failWith = (_) async => http.Response('down', 503);
        gate.release();
        await automatic;

        final stored = await store.readWidget(1);
        expect(ids(stored), ids(newer));
        expect(stored.snapshot!.fetchedAt, t2);
        expect(stored.lastFailure, isNull);
      },
    );

    test(
      'FR-ERR-04 a slower failed manual refresh keeps newer automatic data',
      () async {
        await manual();
        // Stored feed URLs: the manual refresh starts with station_status.
        final gate = feed.hold('station_status');
        final failing = manual(now: t2);
        await gate.arrived;

        await service.automaticRefresh(widgetIds: [1], now: t1);
        feed.failWith = (_) async => http.Response('down', 503);
        gate.release();
        final result = await failing;

        final stored = await store.readWidget(1);
        expect(stored.snapshot!.fetchedAt, t1, reason: 'not reverted to t0');
        expect(stored.lastFailure, RefreshFailure.serviceUnavailable);
        expect(result.snapshot!.fetchedAt, t1);
      },
    );
  });

  test('AC-10.4 location failure keeps the set with its notice', () async {
    await manual();
    final d = await service.recordLocationFailure(1);
    expect(ids(d), ['1406', '2403', '1413']);
    expect(d.snapshot!.fetchedAt, t0);
    expect(d.lastFailure, RefreshFailure.locationUnavailable);
  });

  test('AC-18.3 a replaced distance module changes nothing else', () async {
    final s = RefreshService(
      client: feed.client(),
      store: store,
      distance: const _Constant(10),
    );
    final d = await s.manualRefresh(
      widgetId: 1,
      origin: sol,
      size: WidgetSize.expanded,
      now: t0,
    );
    expect(d.snapshot!.stations, hasLength(3));
    expect(d.snapshot!.stations.every((x) => x.distanceMeters == 10), isTrue);
  });

  test('GbfsFeeds are stored with their discovery time', () async {
    await manual();
    final stored = (await store.readFeeds())!;
    expect(stored.feeds, isA<GbfsFeeds>());
    expect(stored.discoveredAt, t0);
  });

  // Q-029 → D-044: stored feed URLs are reused; discovery only when needed.
  group('feed URLs (FR-DAT-06 to FR-DAT-08)', () {
    test('AC-10.6 a manual refresh reuses the stored URLs', () async {
      await manual();
      feed.requests.clear();
      await manual(now: t0.add(const Duration(hours: 1)));
      expect(feed.feedsRequested, ['station_status']);
    });

    test(
      'a manual refresh reads discovery again after more than 24 h',
      () async {
        await manual();
        feed.requests.clear();
        await manual(now: t0.add(const Duration(hours: 24)));
        expect(feed.feedsRequested, ['station_status']);
        await manual(now: t0.add(const Duration(hours: 24, seconds: 1)));
        expect(feed.feedsRequested, [
          'station_status',
          'discovery',
          'station_status',
          'station_information',
        ]);
      },
    );

    test('automatic refreshes never read discovery for age', () async {
      await manual();
      feed.requests.clear();
      await service.automaticRefresh(
        widgetIds: [1],
        now: t0.add(const Duration(days: 3)),
      );
      expect(feed.feedsRequested, ['station_status']);
    });

    test('AC-15.4 a 404 reads discovery again and retries the feed', () async {
      await manual();
      feed
        ..requests.clear()
        ..next['station_status'] = [http.Response('gone', 404)]
        ..discoveryBody = fixtureText('gbfs.json')
            .replaceAll('/v2/en/station_status', '/v3/en/station_status');
      final d = await manual(now: t0.add(const Duration(minutes: 5)));
      expect(d.lastFailure, isNull);
      expect(feed.feedsRequested, [
        'station_status',
        'discovery',
        'station_status',
      ]);
      expect(feed.requests.last.path, contains('/v3/'));
      expect(
        (await store.readFeeds())!.feeds.stationStatus.path,
        contains('/v3/'),
        reason: 'the new URLs are stored',
      );
    });

    test('an invalid document also reads discovery again', () async {
      await manual();
      feed
        ..requests.clear()
        ..next['station_status'] = [http.Response('<html>', 200)];
      final d = (await service.automaticRefresh(
        widgetIds: [1],
        now: t0.add(const Duration(minutes: 15)),
      ))[1]!;
      expect(d.lastFailure, isNull);
      expect(feed.feedsRequested, [
        'station_status',
        'discovery',
        'station_status',
      ]);
    });

    test('discovery is read again at most once per refresh', () async {
      await manual();
      feed
        ..requests.clear()
        ..next['station_status'] = [
          http.Response('gone', 404),
          http.Response('gone', 404),
        ];
      final d = await manual(now: t0.add(const Duration(minutes: 5)));
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
      expect(feed.feedsRequested, [
        'station_status',
        'discovery',
        'station_status',
      ]);
    });

    test('AC-15.5 server errors, timeouts and no connection never trigger '
        'discovery', () async {
      await manual();
      for (final answer in [
        () async => http.Response('down', 503),
        () async => throw http.ClientException('offline'),
      ]) {
        feed
          ..requests.clear()
          ..next['station_status'] = [];
        feed.failWith = (_) => answer();
        final d = await manual(now: t0.add(const Duration(minutes: 5)));
        expect(d.lastFailure, isNotNull);
        expect(feed.feedsRequested, ['station_status']);
      }
      feed
        ..failWith = null
        ..requests.clear();
      final slow = RefreshService(
        client: feed.client(timeout: const Duration(milliseconds: 20)),
        store: store,
      );
      feed.hold('station_status');
      final d = await slow.manualRefresh(
        widgetId: 1,
        origin: sol,
        size: WidgetSize.expanded,
        now: t0.add(const Duration(minutes: 6)),
      );
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
      expect(feed.feedsRequested, ['station_status']);
    });

    test('a failed discovery keeps the previous URLs', () async {
      await manual();
      final before = (await store.readFeeds())!;
      feed
        ..requests.clear()
        ..next['discovery'] = [http.Response('down', 503)];
      // More than 24 h: discovery is due, fails, the old URLs are used.
      final d = await manual(now: t0.add(const Duration(hours: 25)));
      expect(d.lastFailure, isNull);
      expect(feed.feedsRequested.take(2), ['discovery', 'station_status']);
      final after = (await store.readFeeds())!;
      expect(after.feeds.stationStatus, before.feeds.stationStatus);
      expect(after.discoveredAt, t0, reason: 'still due next time');
    });

    test('without stored URLs a failed discovery fails the refresh', () async {
      feed.next['discovery'] = [http.Response('down', 503)];
      final d = await manual();
      expect(d.lastFailure, RefreshFailure.serviceUnavailable);
      expect(feed.feedsRequested, ['discovery']);
    });

    test('automatic refresh after losing the URLs reads discovery', () async {
      await manual();
      await store.deleteFeeds();
      feed.requests.clear();
      await service.automaticRefresh(
        widgetIds: [1],
        now: t0.add(const Duration(minutes: 15)),
      );
      expect(feed.feedsRequested, ['discovery', 'station_status']);
    });
  });

  // Q-027 → D-045, D-046.
  group('data freshness', () {
    // The fixture was taken at 2026-11-26 12:41:51 UTC.
    final taken = DateTime.utc(2026, 11, 26, 12, 41, 51);

    test('AC-12.4 the snapshot keeps the feed last_updated', () async {
      final d = await manual(now: taken.add(const Duration(minutes: 2)));
      expect(d.snapshot!.feedUpdatedAt, taken);
      expect(d.snapshot!.dataTime, taken);
    });

    test(
      'AC-06.5 stations silent for more than 60 min are not selected',
      () async {
        final statuses = parseStationStatus(fixtureJson('station_status.json'))
            .stations;
        final at = taken.add(const Duration(minutes: 30));
        final silent = {
          for (final e in statuses.entries)
            if (e.value.isSilentAt(at)) e.key,
        };
        expect(silent, isNotEmpty, reason: 'the fixture has silent stations');
        final d = await manual(now: at);
        expect(ids(d).toSet().intersection(silent), isEmpty);
      },
    );
  });
}

class _Constant implements DistanceCalculator {
  const _Constant(this.meters);
  final double meters;

  @override
  double metersBetween(GeoPoint a, GeoPoint b) => meters;
}
