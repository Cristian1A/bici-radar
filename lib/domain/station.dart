/// Value types shared by the domain layer.
///
/// Pure Dart: no Flutter, Android or I/O imports (architecture skill).
library;

/// A point on the Earth in decimal degrees (WGS 84).
class GeoPoint {
  const GeoPoint(this.lat, this.lon);

  final double lat;
  final double lon;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);

  // No toString with coordinates on purpose: positions must never end up in
  // logs or crash reports (NFR-PRIV-01, NFR-PRIV-02).
  @override
  String toString() => 'GeoPoint(<redacted>)';
}

/// Live availability of one station, from GBFS `station_status`.
class Availability {
  const Availability({
    required this.bikes,
    required this.docks,
    required this.isInstalled,
    required this.isRenting,
    required this.status,
  });

  /// `num_bikes_available`.
  final int bikes;

  /// `num_docks_available`.
  final int docks;

  /// `is_installed`.
  final bool isInstalled;

  /// `is_renting`.
  final bool isRenting;

  /// `status` (e.g. `IN_SERVICE`), or null if the feed omits it.
  final String? status;

  /// In-service station as defined in srs.md §1 (D-010, FR-SEL-01):
  /// `is_installed`, `is_renting` and `status = IN_SERVICE`.
  bool get inService => isInstalled && isRenting && status == 'IN_SERVICE';
}

/// A station with its static data (`station_information`) and, if present in
/// `station_status`, its availability. The data layer joins both by
/// `station_id` (FR-DAT-02).
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.location,
    this.availability,
  });

  final String id;

  /// Raw feed name, possibly with the `"N - "` prefix (see `displayName`).
  final String name;
  final GeoPoint location;

  /// Null when the station is missing from `station_status`.
  final Availability? availability;

  bool get inService => availability?.inService ?? false;
}

/// A station in the shown set (srs.md §1), as stored in the snapshot.
class ShownStation {
  const ShownStation({
    required this.id,
    required this.name,
    required this.location,
    required this.distanceMeters,
    required this.availability,
  });

  final String id;
  final String name;

  /// Destination for the walking route (FR-INT-02).
  final GeoPoint location;

  /// Distance at the last manual refresh. Automatic refreshes keep it, since
  /// they do not obtain location (FR-REF-02).
  final double distanceMeters;

  /// Null when the station disappeared from the feed.
  final Availability? availability;

  /// The row shows "Unavailable" instead of figures (FR-DSP-14, D-031).
  bool get isUnavailable => !(availability?.inService ?? false);

  ShownStation withAvailability(Availability? value) => ShownStation(
    id: id,
    name: name,
    location: location,
    distanceMeters: distanceMeters,
    availability: value,
  );
}

/// The last good data stored on the device (srs.md §1, FR-DAT-04).
class Snapshot {
  Snapshot({required this.fetchedAt, required List<ShownStation> stations})
    : stations = List.unmodifiable(stations);

  /// Time of the last successful refresh. A failed refresh never changes it
  /// (FR-ERR-04).
  final DateTime fetchedAt;

  /// Shown set sorted by distance. Empty means "No stations nearby".
  final List<ShownStation> stations;
}
