import 'package:bici_radar/data/gbfs_parser.dart';
import 'package:bici_radar/data/snapshot_store.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:bici_radar/domain/widget_state.dart';
import 'package:test/test.dart';

final t0 = DateTime.utc(2026, 11, 26, 10, 30);

Snapshot sample() => Snapshot(
  fetchedAt: t0,
  stations: const [
    ShownStation(
      id: '1406',
      name: '2 - Metro Callao',
      location: GeoPoint(40.4204, -3.70569),
      distanceMeters: 431.09,
      availability: Availability(
        bikes: 8,
        docks: 16,
        isInstalled: true,
        isRenting: true,
        status: 'IN_SERVICE',
      ),
    ),
    ShownStation(
      id: '2403',
      name: '22 - Jacometrezo',
      location: GeoPoint(40.42, -3.707),
      distanceMeters: 443.4,
      availability: null,
    ),
  ],
);

void main() {
  late MemoryKeyValueStore kv;
  late SnapshotStore store;
  setUp(() {
    kv = MemoryKeyValueStore();
    store = SnapshotStore(kv, networkId: 'bicimad');
  });

  test('NFR-REL-01 widget data survives a write/read round trip', () async {
    await store.writeWidget(
      7,
      WidgetData(snapshot: sample(), lastFailure: RefreshFailure.noConnection),
    );
    final back = await store.readWidget(7);
    expect(back.lastFailure, RefreshFailure.noConnection);
    final s = back.snapshot!;
    expect(s.fetchedAt, t0);
    expect([for (final x in s.stations) x.id], ['1406', '2403']);
    expect(s.stations.first.name, '2 - Metro Callao');
    expect(s.stations.first.location, const GeoPoint(40.4204, -3.70569));
    expect(s.stations.first.distanceMeters, 431.09);
    expect(s.stations.first.availability!.bikes, 8);
    expect(s.stations.first.availability!.inService, isTrue);
    expect(s.stations.last.isUnavailable, isTrue);
  });

  test('an unknown widget has no data', () async {
    final d = await store.readWidget(1);
    expect(d.snapshot, isNull);
    expect(d.lastFailure, isNull);
  });

  test('corrupt stored data reads as absent instead of crashing', () async {
    kv.values['bicimad.widget.3'] = '{"snapshot": {"fetched_at": 5}}';
    kv.values['bicimad.feeds'] = 'not json';
    kv.values['bicimad.station_information'] = '[]';
    expect((await store.readWidget(3)).snapshot, isNull);
    expect(await store.readFeeds(), isNull);
    expect(await store.readStationInfo(), isNull);
  });

  test('widgets are stored separately and can be deleted', () async {
    await store.writeWidget(1, WidgetData(snapshot: sample()));
    await store.writeWidget(2, const WidgetData());
    await store.deleteWidget(1);
    expect((await store.readWidget(1)).snapshot, isNull);
    expect(kv.values.keys, ['bicimad.widget.2']);
  });

  test('station information cache keeps its download time (D-033)', () async {
    await store.writeStationInfo(
      StationInfoCache(
        fetchedAt: t0,
        infos: const [
          StationInfo(id: '1', name: '1 - Sol', location: GeoPoint(40.4, -3.7)),
        ],
      ),
    );
    final back = (await store.readStationInfo())!;
    expect(back.fetchedAt, t0);
    expect(back.infos.single.name, '1 - Sol');
  });

  test('feed URLs round trip with their discovery time (D-044)', () async {
    final at = DateTime.utc(2026, 11, 30, 12);
    await store.writeFeeds(
      GbfsFeeds(
        stationInformation: Uri.parse('https://x.test/i'),
        stationStatus: Uri.parse('https://x.test/s'),
      ),
      discoveredAt: at,
    );
    final stored = (await store.readFeeds())!;
    expect(stored.feeds.stationStatus.path, '/s');
    expect(stored.discoveredAt, at);
    await store.deleteFeeds();
    expect(await store.readFeeds(), isNull);
  });

  test('feed URLs stored before D-044 read as discovered long ago', () async {
    await kv.write(
      'bicimad.feeds',
      '{"station_information": "https://x.test/i", '
          '"station_status": "https://x.test/s"}',
    );
    final stored = (await store.readFeeds())!;
    expect(
      stored.discoveredAt,
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  });

  test('new fields round trip; data stored without them still reads', () async {
    final snap = Snapshot(
      fetchedAt: DateTime.utc(2026, 11, 30, 12),
      feedUpdatedAt: DateTime.utc(2026, 11, 30, 11, 58),
      stations: [
        ShownStation(
          id: 'v',
          name: 'Virtual',
          location: const GeoPoint(40.42, -3.69),
          distanceMeters: 120,
          isVirtual: true,
          silent: true,
          availability: Availability(
            bikes: 1,
            docks: null,
            isInstalled: true,
            isRenting: true,
            status: 'IN_SERVICE',
            lastReported: DateTime.utc(2026, 11, 30, 10),
          ),
        ),
      ],
    );
    await store.writeWidget(7, WidgetData(snapshot: snap));
    final read = (await store.readWidget(7)).snapshot!;
    expect(read.feedUpdatedAt, snap.feedUpdatedAt);
    final s = read.stations.single;
    expect(s.isVirtual, isTrue);
    expect(s.silent, isTrue);
    expect(s.availability!.docks, isNull);
    expect(s.availability!.lastReported, DateTime.utc(2026, 11, 30, 10));

    // A widget stored by the previous version (no new fields).
    await kv.write(
      'bicimad.widget.8',
      '{"last_failure": null, "snapshot": {"fetched_at": "2026-11-26T10:00:00.000Z", '
          '"stations": [{"id": "1", "name": "A", "location": {"lat": 40.4, "lon": -3.7}, '
          '"distance_m": 100, "availability": {"bikes": 2, "docks": 3, '
          '"is_installed": true, "is_renting": true, "status": "IN_SERVICE"}}]}}',
    );
    final old = (await store.readWidget(8)).snapshot!;
    expect(old.feedUpdatedAt, isNull);
    expect(old.dataTime, old.fetchedAt);
    expect(old.stations.single.silent, isFalse);
    expect(old.stations.single.availability!.docks, 3);
  });

  test('keys are namespaced by network (NFR-EXT-01)', () async {
    final rivas = SnapshotStore(kv, networkId: 'rivas');
    await rivas.writeWidget(1, WidgetData(snapshot: sample()));
    expect((await store.readWidget(1)).snapshot, isNull);
  });
}
