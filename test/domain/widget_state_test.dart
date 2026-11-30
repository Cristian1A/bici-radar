import 'package:bici_radar/domain/station.dart';
import 'package:bici_radar/domain/widget_state.dart';
import 'package:test/test.dart';

final t0 = DateTime.utc(2026, 11, 26, 10);

Snapshot snapshot({bool empty = false}) => Snapshot(
  fetchedAt: t0,
  stations: [
    if (!empty)
      const ShownStation(
        id: 'a',
        name: 'Plaza Elíptica',
        location: GeoPoint(0, 0),
        distanceMeters: 240,
        availability: Availability(
          bikes: 8,
          docks: 12,
          isInstalled: true,
          isRenting: true,
          status: 'IN_SERVICE',
        ),
      ),
  ],
);

WidgetState resolve({
  LocationPermission permission = LocationPermission.precise,
  bool refreshing = false,
  Snapshot? snap,
  RefreshFailure? failure,
  Duration age = Duration.zero,
}) => resolveWidgetState(
  permission: permission,
  refreshing: refreshing,
  snapshot: snap,
  lastFailure: failure,
  now: t0.add(age),
);

StationsState stationsState(WidgetState s) {
  expect(s, isA<StationsState>());
  return s as StationsState;
}

void main() {
  group('isStale (FR-DSP-07, D-013)', () {
    test('exactly 15 min is not stale', () {
      expect(
        isStale(fetchedAt: t0, now: t0.add(const Duration(minutes: 15))),
        isFalse,
      );
    });

    test('AC-12.2 15 min + 1 s is stale', () {
      expect(
        isStale(
          fetchedAt: t0,
          now: t0.add(const Duration(minutes: 15, seconds: 1)),
        ),
        isTrue,
      );
    });
  });

  group('resolveWidgetState (srs.md §6)', () {
    test('AC-04.1 S1 without permission, even with data', () {
      expect(
        resolve(permission: LocationPermission.none, snap: snapshot()),
        isA<NoPermissionState>(),
      );
    });

    test('AC-04.2 S2 with approximate location, no stations', () {
      expect(
        resolve(permission: LocationPermission.approximate, snap: snapshot()),
        isA<ApproximateLocationState>(),
      );
    });

    test('AC-10.1 S3 while refreshing keeps the previous data', () {
      final s = snapshot();
      final r = resolve(refreshing: true, snap: s);
      expect(r, isA<LoadingState>());
      expect((r as LoadingState).previous, same(s));
    });

    test('S4 fresh data without notice', () {
      final r = resolve(snap: snapshot(), age: const Duration(minutes: 7));
      expect(r, isA<StationsState>());
      r as StationsState;
      expect(r.stale, isFalse);
      expect(r.notice, isNull);
    });

    test('AC-12.2 S5 stale data', () {
      final r = resolve(snap: snapshot(), age: const Duration(minutes: 16));
      expect((r as StationsState).stale, isTrue);
    });

    test('AC-15.1 S6 keeps the data with the "No connection" notice', () {
      final s = snapshot();
      final r = stationsState(
        resolve(snap: s, failure: RefreshFailure.noConnection),
      );
      expect(r.snapshot, same(s));
      expect(r.notice, RefreshFailure.noConnection);
    });

    test('AC-15.2 S6 "Service unavailable"', () {
      final r = resolve(
        snap: snapshot(),
        failure: RefreshFailure.serviceUnavailable,
      );
      expect((r as StationsState).notice, RefreshFailure.serviceUnavailable);
    });

    test('AC-10.4 S6 "Couldn\'t get your location"', () {
      final r = resolve(
        snap: snapshot(),
        failure: RefreshFailure.locationUnavailable,
      );
      expect((r as StationsState).notice, RefreshFailure.locationUnavailable);
    });

    test('S5 and S6 combine: stale data with a notice', () {
      final r = stationsState(
        resolve(
          snap: snapshot(),
          failure: RefreshFailure.noConnection,
          age: const Duration(hours: 2),
        ),
      );
      expect(r.stale, isTrue);
      expect(r.notice, RefreshFailure.noConnection);
    });

    test('AC-09.1 S7 empty shown set', () {
      expect(
        resolve(snap: snapshot(empty: true)),
        isA<NoStationsNearbyState>(),
      );
    });

    test('AC-15.3 S8 refresh failed with no data', () {
      final r = resolve(failure: RefreshFailure.serviceUnavailable);
      expect(r, isA<ErrorWithoutDataState>());
      expect(
        (r as ErrorWithoutDataState).failure,
        RefreshFailure.serviceUnavailable,
      );
    });

    test('no data, no refresh and no failure falls back to S8 (Q-023)', () {
      expect(resolve(), isA<ErrorWithoutDataState>());
    });
  });

  test('AC-12.4 S5 uses the feed time when it is older (D-045)', () {
    // Downloaded just now, but the feed itself is 20 min old.
    final snap = Snapshot(
      fetchedAt: t0,
      feedUpdatedAt: t0.subtract(const Duration(minutes: 20)),
      stations: snapshot().stations,
    );
    expect(stationsState(resolve(snap: snap)).stale, isTrue);
    expect(stationsState(resolve(snap: snapshot())).stale, isFalse);
  });
}
