import 'package:bici_radar/domain/distance.dart';
import 'package:bici_radar/domain/selection.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:test/test.dart';

/// Distance fake: a station at longitude `x` is `x` metres away from the
/// origin. Also proves selection works with any DistanceCalculator (AC-18.3).
class LonAsMeters implements DistanceCalculator {
  const LonAsMeters();

  @override
  double metersBetween(GeoPoint a, GeoPoint b) => (b.lon - a.lon).abs();
}

const origin = GeoPoint(0, 0);

Availability avail({
  int bikes = 5,
  int docks = 10,
  bool isInstalled = true,
  bool isRenting = true,
  String? status = 'IN_SERVICE',
}) => Availability(
  bikes: bikes,
  docks: docks,
  isInstalled: isInstalled,
  isRenting: isRenting,
  status: status,
);

/// Station [meters] away. Pass `missingFromFeed: true` for a station absent
/// from `station_status`.
Station station(
  String id,
  double meters, {
  Availability? availability,
  bool missingFromFeed = false,
}) => Station(
  id: id,
  name: '$id - Station $id',
  location: GeoPoint(0, meters),
  availability: missingFromFeed ? null : (availability ?? avail()),
);

List<String> ids(List<NearbyStation> s) => [for (final n in s) n.station.id];

List<NearbyStation> select(
  List<Station> stations, {
  WidgetSize size = WidgetSize.expanded,
}) => selectNearest(
  stations: stations,
  origin: origin,
  size: size,
  distance: const LonAsMeters(),
);

void main() {
  group('selectNearest (FR-SEL-01 to FR-SEL-08)', () {
    test('AC-06.1 compact shows only the nearest', () {
      final r = select([
        station('a', 400),
        station('b', 100),
        station('c', 250),
      ], size: WidgetSize.compact);
      expect(ids(r), ['b']);
      expect(r.single.distanceMeters, 100);
    });

    test('AC-07.1 expanded shows the 3 nearest by ascending distance', () {
      final r = select([
        station('a', 900),
        station('b', 100),
        station('c', 700),
        station('d', 300),
        station('e', 500),
      ]);
      expect(ids(r), ['b', 'd', 'e']);
    });

    test('AC-07.2 only 2 within 1 km: shows those 2, none farther', () {
      final r = select([
        station('a', 200),
        station('b', 1500),
        station('c', 800),
        station('d', 3000),
      ]);
      expect(ids(r), ['a', 'c']);
    });

    test('AC-09.1 none within 1 km gives an empty selection', () {
      expect(select([station('a', 1001), station('b', 5000)]), isEmpty);
      expect(select([]), isEmpty);
    });

    test('radius boundary: 999 m and 1000 m included, 1001 m excluded', () {
      final r = select([
        station('a', 999),
        station('b', 1000),
        station('c', 1001),
      ]);
      expect(ids(r), ['a', 'b']);
    });

    test('the radius is configurable (D-009)', () {
      final r = selectNearest(
        stations: [station('a', 400), station('b', 600)],
        origin: origin,
        size: WidgetSize.expanded,
        distance: const LonAsMeters(),
        radiusMeters: 500,
      );
      expect(ids(r), ['a']);
    });

    test(
      'AC-06.3 nearest out of service: the next in-service one is shown',
      () {
        final r = select([
          station('a', 100, availability: avail(status: 'NOT_IN_SERVICE')),
          station('b', 300),
        ], size: WidgetSize.compact);
        expect(ids(r), ['b']);
      },
    );

    test('FR-SEL-01 each out-of-service flag excludes on its own', () {
      final r = select([
        station('installed', 100, availability: avail(isInstalled: false)),
        station('renting', 110, availability: avail(isRenting: false)),
        station('status', 120, availability: avail(status: 'NOT_IN_SERVICE')),
        station('nostatus', 130, availability: avail(status: null)),
        station('nofeed', 140, missingFromFeed: true),
        station('ok', 900),
      ]);
      expect(ids(r), ['ok']);
    });

    test('AC-06.4 a station with 0 bikes is selected like any other', () {
      final r = select([
        station('empty', 100, availability: avail(bikes: 0)),
        station('full', 200),
      ], size: WidgetSize.compact);
      expect(ids(r), ['empty']);
    });

    test('equal distances are ordered by station id', () {
      final r = select([station('b', 100), station('a', 100)]);
      expect(ids(r), ['a', 'b']);
    });

    test('AC-18.3 works with the real geodesic distance too', () {
      final r = selectNearest(
        stations: [
          Station(
            id: 'far',
            name: 'Far',
            location: const GeoPoint(0.02, 0),
            availability: avail(),
          ),
          Station(
            id: 'near',
            name: 'Near',
            location: const GeoPoint(0.001, 0),
            availability: avail(),
          ),
        ],
        origin: origin,
        size: WidgetSize.expanded,
      );
      expect(ids(r), ['near']);
      expect(r.single.distanceMeters, closeTo(111.2, 0.1));
    });
  });

  group('snapshot and automatic refresh (FR-REF-02, FR-DSP-14)', () {
    final t0 = DateTime.utc(2026, 11, 26, 10);
    final t1 = t0.add(const Duration(minutes: 15));

    Snapshot initial() => snapshotFromSelection(
      select([station('a', 100), station('b', 200), station('c', 300)]),
      fetchedAt: t0,
    );

    test('snapshot keeps order, distance and fetch time', () {
      final s = initial();
      expect([for (final x in s.stations) x.id], ['a', 'b', 'c']);
      expect(s.stations.first.distanceMeters, 100);
      expect(s.fetchedAt, t0);
      expect(s.stations.any((x) => x.isUnavailable), isFalse);
    });

    test('AC-11.1 availability is updated', () {
      final s = updateAvailability(
        initial(),
        statuses: {
          'a': avail(bikes: 0),
          'b': avail(bikes: 2),
          'c': avail(bikes: 9),
        },
        fetchedAt: t1,
      );
      expect([for (final x in s.stations) x.availability!.bikes], [0, 2, 9]);
      expect(s.fetchedAt, t1);
    });

    test('AC-11.2 the set of stations and distances do not change', () {
      final s = updateAvailability(
        initial(),
        statuses: {'a': avail(), 'b': avail(), 'c': avail(), 'z': avail()},
        fetchedAt: t1,
      );
      expect([for (final x in s.stations) x.id], ['a', 'b', 'c']);
      expect([for (final x in s.stations) x.distanceMeters], [100, 200, 300]);
    });

    test(
      'AC-11.6 out of service or missing from the feed shows Unavailable',
      () {
        final s = updateAvailability(
          initial(),
          statuses: {
            'a': avail(status: 'NOT_IN_SERVICE'),
            'c': avail(),
          },
          fetchedAt: t1,
        );
        expect(
          [for (final x in s.stations) x.isUnavailable],
          [true, true, false],
        );
      },
    );

    test('snapshot station list cannot be modified', () {
      expect(() => initial().stations.clear(), throwsUnsupportedError);
    });
  });
}
