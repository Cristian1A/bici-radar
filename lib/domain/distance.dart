import 'dart:math' as math;

import 'station.dart';

/// Distance between two points in metres, behind an interface so it can be
/// replaced by a routing provider later (NFR-EXT-02, D-021).
abstract interface class DistanceCalculator {
  double metersBetween(GeoPoint a, GeoPoint b);
}

/// Straight-line distance on the Earth's surface (FR-SEL-02, D-021).
///
/// Uses the haversine formula on a sphere of mean radius 6,371,008.8 m. The
/// error versus the ellipsoid is below 0.5 %, i.e. under 5 m at 1 km, which
/// is smaller than the 10 m display rounding (FR-DSP-04).
class GeodesicDistance implements DistanceCalculator {
  const GeodesicDistance();

  static const double _earthRadiusMeters = 6371008.8;

  @override
  double metersBetween(GeoPoint a, GeoPoint b) {
    final lat1 = _rad(a.lat);
    final lat2 = _rad(b.lat);
    final dLat = lat2 - lat1;
    final dLon = _rad(b.lon - a.lon);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLon / 2), 2);
    return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  static double _rad(double deg) => deg * math.pi / 180;
}
