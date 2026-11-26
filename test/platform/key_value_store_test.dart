import 'package:bici_radar/data/snapshot_store.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:bici_radar/platform/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('reads, writes and deletes strings', () async {
    final kv = SharedPreferencesKeyValueStore();
    expect(await kv.read('a'), isNull);
    await kv.write('a', 'one');
    expect(await kv.read('a'), 'one');
    await kv.delete('a');
    expect(await kv.read('a'), isNull);
  });

  test('keys are namespaced', () async {
    await SharedPreferencesKeyValueStore().write('a', 'one');
    final keys = await SharedPreferencesAsync().getKeys();
    expect(keys, {'biciradar.a'});
  });

  test('NFR-REL-01 a new instance sees what another one stored', () async {
    final first = SnapshotStore(
      SharedPreferencesKeyValueStore(),
      networkId: 'bicimad',
    );
    await first.writeWidget(
      1,
      WidgetData(
        snapshot: Snapshot(
          fetchedAt: DateTime.utc(2026, 11, 26, 10),
          stations: const [
            ShownStation(
              id: '1406',
              name: '2 - Metro Callao',
              location: GeoPoint(40.4204, -3.70569),
              distanceMeters: 431,
              availability: null,
            ),
          ],
        ),
      ),
    );
    // A fresh store, as after process death (same platform storage).
    final second = SnapshotStore(
      SharedPreferencesKeyValueStore(),
      networkId: 'bicimad',
    );
    final data = await second.readWidget(1);
    expect(data.snapshot!.stations.single.id, '1406');
    expect(data.snapshot!.fetchedAt, DateTime.utc(2026, 11, 26, 10));
  });
}
