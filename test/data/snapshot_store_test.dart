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

  test('feed URLs round trip', () async {
    await store.writeFeeds(
      GbfsFeeds(
        stationInformation: Uri.parse('https://x.test/i'),
        stationStatus: Uri.parse('https://x.test/s'),
      ),
    );
    expect((await store.readFeeds())!.stationStatus.path, '/s');
  });

  test('keys are namespaced by network (NFR-EXT-01)', () async {
    final rivas = SnapshotStore(kv, networkId: 'rivas');
    await rivas.writeWidget(1, WidgetData(snapshot: sample()));
    expect((await store.readWidget(1)).snapshot, isNull);
  });
}
