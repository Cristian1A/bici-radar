import 'dart:math' as math;

import 'package:bici_radar/data/refresh_service.dart';
import 'package:bici_radar/data/snapshot_store.dart';
import 'package:bici_radar/domain/selection.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:test/test.dart';

import 'fake_feed.dart';
import 'fixtures.dart';

/// Random origins (fixed seed, so failures reproduce) checked against an
/// oracle written directly over the raw fixture JSON, independent of
/// `selectNearest`, `joinStations` and the parser. Each origin runs through
/// every storage situation: nothing stored, feeds and station coordinates
/// stored, automatic refresh with stored feed URLs, and with them lost.
void main() {
  const seed = 20261130;
  const origins = 200;
  // The fixture was taken at 12:41:51 UTC; origins run from then on, so
  // more and more stations fall silent (D-046) as the minutes pass.
  final t0 = DateTime.utc(2026, 11, 26, 12, 41, 51);

  final rawInfo = _rows(fixtureJson('station_information.json'));
  final rawStatus = {
    for (final s in _rows(fixtureJson('station_status.json')))
      s['station_id']! as String: s,
  };

  /// FR-SEL-01..06 and FR-SEL-10 recomputed by hand from the raw feeds.
  List<String> oracle(
    GeoPoint o,
    WidgetSize size,
    DateTime now, {
    bool silence = true,
  }) {
    final candidates = <(double, String)>[];
    for (final i in rawInfo) {
      final s = rawStatus[i['station_id']];
      if (s == null) continue;
      if (s['is_installed'] != true ||
          s['is_renting'] != true ||
          (s['status'] != null && s['status'] != 'IN_SERVICE')) {
        continue;
      }
      final reported = s['last_reported']! as int;
      final silent =
          i['is_virtual_station'] != true &&
          reported > 0 &&
          now.millisecondsSinceEpoch - reported * 1000 > 60 * 60 * 1000;
      if (silence && silent) continue;
      final d = _haversine(
        o.lat,
        o.lon,
        (i['lat']! as num).toDouble(),
        (i['lon']! as num).toDouble(),
      );
      if (d <= 1000) candidates.add((d, i['station_id']! as String));
    }
    candidates.sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    return [for (final c in candidates.take(size.maxStations)) c.$2];
  }

  final random = math.Random(seed);
  GeoPoint randomOrigin(int i) {
    double between(double a, double b) => a + random.nextDouble() * (b - a);
    return switch (i % 20) {
      // 60 %: around Sol, where the fixture has its 77 stations.
      < 12 => GeoPoint(between(40.400, 40.433), between(-3.725, -3.682)),
      // 25 %: anywhere in Madrid's network area (mostly no fixture stations).
      < 17 => GeoPoint(between(40.33, 40.52), between(-3.83, -3.53)),
      // 15 %: anywhere on Earth.
      _ => GeoPoint(between(-80, 80), between(-180, 180)),
    };
  }

  test('$origins random origins match the oracle in every storage '
      'situation (seed $seed)', () async {
    final warmFeed = FakeFeed();
    final warmKv = MemoryKeyValueStore();
    final warmStore = SnapshotStore(warmKv, networkId: 'bicimad');
    final warm = RefreshService(client: warmFeed.client(), store: warmStore);
    // Store feeds and station coordinates once, as after an earlier refresh.
    await warm.manualRefresh(
      widgetId: 0,
      origin: const GeoPoint(40.4169, -3.7035),
      size: WidgetSize.compact,
      now: t0,
    );

    var withStations = 0;
    var silenceMattered = 0;
    for (var i = 0; i < origins; i++) {
      final origin = randomOrigin(i);
      final size = i.isEven ? WidgetSize.expanded : WidgetSize.compact;
      final now = t0.add(Duration(minutes: i + 1));
      final expected = oracle(origin, size, now);
      if (expected.isNotEmpty) withStations++;
      final withoutRule = oracle(origin, size, now, silence: false);
      if ('$withoutRule' != '$expected') silenceMattered++;
      final reason = 'origin #$i (seed $seed), $size';

      // 1. Nothing stored: discovery, status and information.
      final coldFeed = FakeFeed();
      final cold = RefreshService(
        client: coldFeed.client(),
        store: SnapshotStore(MemoryKeyValueStore(), networkId: 'bicimad'),
      );
      final c = await cold.manualRefresh(
        widgetId: 1,
        origin: origin,
        size: size,
        now: now,
      );
      expect(_ids(c), expected, reason: 'cold $reason');
      expect(coldFeed.feedsRequested, [
        'discovery',
        'station_status',
        'station_information',
      ], reason: reason);

      // 2. Feeds and station coordinates stored: only station_status
      // (D-044: the stored feed URLs are reused, no discovery).
      // Unless step 4 of the previous origin left no stored URLs behind
      // (a widget without stations downloads nothing, so nothing restores
      // them): then discovery is read first (FR-DAT-07).
      final hadUrls = await warmStore.readFeeds() != null;
      warmFeed.requests.clear();
      final w = await warm.manualRefresh(
        widgetId: 1,
        origin: origin,
        size: size,
        now: now,
      );
      expect(_ids(w), expected, reason: 'warm $reason');
      expect(warmFeed.feedsRequested, [
        if (!hadUrls) 'discovery',
        'station_status',
      ], reason: reason);
      for (final s in w.snapshot!.stations) {
        expect(s.distanceMeters, lessThanOrEqualTo(1000), reason: reason);
      }

      // 3. Automatic with stored feed URLs: no discovery, same set. A few
      // seconds later no station can fall silent in between, so every row
      // keeps its figures.
      warmFeed.requests.clear();
      final a = (await warm.automaticRefresh(
        widgetIds: [1],
        now: now.add(const Duration(seconds: 30)),
      ))[1]!;
      expect(_ids(a), expected, reason: 'automatic $reason');
      expect(
        [for (final s in a.snapshot!.stations) s.distanceMeters],
        [for (final s in w.snapshot!.stations) s.distanceMeters],
        reason: 'FR-REF-02 $reason',
      );
      expect(
        warmFeed.feedsRequested,
        expected.isEmpty ? isEmpty : ['station_status'],
        reason: reason,
      );

      // 4. Automatic after losing the stored feed URLs: discovery again.
      await warmStore.deleteFeeds();
      warmFeed.requests.clear();
      final l = (await warm.automaticRefresh(
        widgetIds: [1],
        now: now.add(const Duration(seconds: 45)),
      ))[1]!;
      expect(_ids(l), expected, reason: 'feeds lost $reason');
      expect(
        warmFeed.feedsRequested,
        expected.isEmpty ? isEmpty : ['discovery', 'station_status'],
        reason: reason,
      );

      // NFR-PRIV-01: no request carries the origin.
      for (final u in [...coldFeed.requests, ...warmFeed.requests]) {
        expect(u.query, isEmpty, reason: reason);
      }
    }
    // The sample must exercise both outcomes and the silent rule, or it
    // proves little.
    expect(withStations, greaterThan(origins ~/ 5));
    expect(withStations, lessThan(origins));
    expect(silenceMattered, greaterThan(10));
  });
}

List<String> _ids(WidgetData d) => [for (final s in d.snapshot!.stations) s.id];

List<Map<String, Object?>> _rows(Object? json) => [
  for (final s
      in ((json! as Map<String, Object?>)['data']!
              as Map<String, Object?>)['stations']!
          as List<Object?>)
    s! as Map<String, Object?>,
];

double _haversine(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371008.8;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(h)));
}
