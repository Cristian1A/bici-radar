import 'package:bici_radar/domain/distance.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:test/test.dart';

void main() {
  group('GeodesicDistance (FR-SEL-02, D-021)', () {
    const d = GeodesicDistance();

    test('same point is 0 m', () {
      const p = GeoPoint(40.4168, -3.7038);
      expect(d.metersBetween(p, p), 0);
    });

    test('one degree of latitude is about 111.2 km', () {
      expect(
        d.metersBetween(const GeoPoint(0, 0), const GeoPoint(1, 0)),
        closeTo(111195, 1),
      );
    });

    test('about 1 km north in Madrid', () {
      expect(
        d.metersBetween(
          const GeoPoint(40.4168, -3.7038),
          const GeoPoint(40.4258, -3.7038),
        ),
        closeTo(1000.8, 0.5),
      );
    });

    test('is symmetric', () {
      const a = GeoPoint(40.4168, -3.7038);
      const b = GeoPoint(40.4093, -3.6927);
      expect(d.metersBetween(a, b), closeTo(d.metersBetween(b, a), 1e-9));
    });
  });

  test('GeoPoint.toString never prints coordinates (NFR-PRIV-02)', () {
    expect(const GeoPoint(40.4168, -3.7038).toString(), isNot(contains('40')));
  });
}
