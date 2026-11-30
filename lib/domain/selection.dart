import 'distance.dart';
import 'station.dart';

/// Default maximum distance for a station to count as nearby (D-009).
/// Provisional and configurable: pass another value to [selectNearest].
const double defaultRadiusMeters = 1000;

/// The two fixed widget sizes (FR-CFG-01, D-003, D-023).
enum WidgetSize {
  compact(maxStations: 1),
  expanded(maxStations: 3);

  const WidgetSize({required this.maxStations});

  /// N in srs.md §1.
  final int maxStations;
}

/// A station selected for display, with its distance to the user at the time
/// of the manual refresh.
class NearbyStation {
  const NearbyStation({required this.station, required this.distanceMeters});

  final Station station;
  final double distanceMeters;
}

/// Selects the stations shown on a manual refresh (FR-SEL-01 to FR-SEL-07).
///
/// 1. Discards stations not in service (FR-SEL-01) or silent for more than
///    60 min at [now] (FR-SEL-10, D-046). Empty stations stay (FR-SEL-07).
/// 2. Computes the distance from [origin] (FR-SEL-02).
/// 3. Discards stations farther than [radiusMeters]; the radius itself is
///    included (FR-SEL-03).
/// 4. Sorts by ascending distance (FR-SEL-04), ties by station id so the
///    result is deterministic.
/// 5. Keeps at most `size.maxStations`, never filling with farther stations
///    (FR-SEL-05, FR-SEL-06).
///
/// An empty result means "No stations nearby" (FR-SEL-08).
List<NearbyStation> selectNearest({
  required Iterable<Station> stations,
  required GeoPoint origin,
  required WidgetSize size,
  required DateTime now,
  DistanceCalculator distance = const GeodesicDistance(),
  double radiusMeters = defaultRadiusMeters,
}) {
  final candidates = <NearbyStation>[
    for (final s in stations)
      if (s.isSelectableAt(now))
        NearbyStation(
          station: s,
          distanceMeters: distance.metersBetween(origin, s.location),
        ),
  ]..removeWhere((n) => n.distanceMeters > radiusMeters);

  candidates.sort((a, b) {
    final byDistance = a.distanceMeters.compareTo(b.distanceMeters);
    return byDistance != 0 ? byDistance : a.station.id.compareTo(b.station.id);
  });

  return candidates.take(size.maxStations).toList(growable: false);
}

/// Builds the snapshot stored after a successful manual refresh (FR-DAT-04).
/// [feedUpdatedAt] is the `station_status` `last_updated` (D-045).
Snapshot snapshotFromSelection(
  List<NearbyStation> selection, {
  required DateTime fetchedAt,
  DateTime? feedUpdatedAt,
}) => Snapshot(
  fetchedAt: fetchedAt,
  feedUpdatedAt: feedUpdatedAt,
  stations: [
    for (final n in selection)
      ShownStation(
        id: n.station.id,
        name: n.station.name,
        location: n.station.location,
        distanceMeters: n.distanceMeters,
        availability: n.station.availability,
        isVirtual: n.station.isVirtual,
      ),
  ],
);

/// Applies an automatic refresh to the shown set (FR-REF-02, FR-SEL-09).
///
/// The set of stations, their order and distances never change: only the
/// availability does. A station missing from [statuses] or no longer in
/// service, or silent for more than 60 min, is shown as "Unavailable"
/// (FR-DSP-14, D-031, D-046).
Snapshot updateAvailability(
  Snapshot snapshot, {
  required Map<String, Availability> statuses,
  required DateTime fetchedAt,
  DateTime? feedUpdatedAt,
}) => Snapshot(
  fetchedAt: fetchedAt,
  feedUpdatedAt: feedUpdatedAt,
  stations: [
    for (final s in snapshot.stations)
      s.withAvailability(statuses[s.id], now: fetchedAt),
  ],
);
