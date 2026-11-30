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

/// A station that has not reported for longer than this is not reliable:
/// it is left out of a manual selection and shown "Unavailable" after an
/// automatic refresh (FR-SEL-10, FR-DSP-14, D-046).
const Duration silentAfter = Duration(minutes: 60);

/// Live availability of one station, from GBFS `station_status`.
class Availability {
  const Availability({
    required this.bikes,
    required this.docks,
    required this.isInstalled,
    required this.isRenting,
    required this.status,
    this.lastReported,
  });

  /// `num_bikes_available`. Overflow bikes (`num_bikes_overflow`, a PBSC
  /// extension) are not counted (D-048).
  final int bikes;

  /// `num_docks_available`, or null when the feed omits it (allowed by GBFS
  /// for virtual stations, D-047).
  final int? docks;

  /// `is_installed`.
  final bool isInstalled;

  /// `is_renting`.
  final bool isRenting;

  /// `status` (e.g. `IN_SERVICE`), a PBSC extension; null if the feed omits
  /// it.
  final String? status;

  /// `last_reported`, or null when the feed omits it or sends 0 (D-046).
  final DateTime? lastReported;

  /// In-service station as defined in srs.md §1 (D-010, D-047):
  /// `is_installed` and `is_renting`, and `status = IN_SERVICE` when the feed
  /// provides `status`.
  bool get inService =>
      isInstalled && isRenting && (status == null || status == 'IN_SERVICE');

  /// True when the station last reported more than [silentAfter] before
  /// [now] (D-046). Exactly 60 min is not silent yet.
  bool isSilentAt(DateTime now) =>
      lastReported != null && now.difference(lastReported!) > silentAfter;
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
    this.isVirtual = false,
  });

  final String id;

  /// Raw feed name, possibly with the `"N - "` prefix (see `displayName`).
  final String name;
  final GeoPoint location;

  /// Null when the station is missing from `station_status`.
  final Availability? availability;

  /// `is_virtual_station`: exempt from the silent-station rule (D-046).
  final bool isVirtual;

  bool get inService => availability?.inService ?? false;

  /// Can be selected on a manual refresh at [now]: in service and not silent
  /// (FR-SEL-01, FR-SEL-10).
  bool isSelectableAt(DateTime now) =>
      inService && (isVirtual || !availability!.isSilentAt(now));
}

/// A station in the shown set (srs.md §1), as stored in the snapshot.
class ShownStation {
  const ShownStation({
    required this.id,
    required this.name,
    required this.location,
    required this.distanceMeters,
    required this.availability,
    this.isVirtual = false,
    this.silent = false,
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

  /// `is_virtual_station` (D-046).
  final bool isVirtual;

  /// The station had not reported for more than [silentAfter] at the last
  /// automatic refresh (D-046).
  final bool silent;

  /// The row shows "Unavailable" instead of figures (FR-DSP-14, D-031,
  /// D-046).
  bool get isUnavailable => silent || !(availability?.inService ?? false);

  /// The same station with the availability of an automatic refresh at
  /// [now].
  ShownStation withAvailability(Availability? value, {required DateTime now}) =>
      ShownStation(
        id: id,
        name: name,
        location: location,
        distanceMeters: distanceMeters,
        availability: value,
        isVirtual: isVirtual,
        silent: !isVirtual && (value?.isSilentAt(now) ?? false),
      );
}

/// The last good data stored on the device (srs.md §1, FR-DAT-04).
class Snapshot {
  Snapshot({
    required this.fetchedAt,
    required List<ShownStation> stations,
    this.feedUpdatedAt,
  }) : stations = List.unmodifiable(stations);

  /// Time of the last successful refresh (download). A failed refresh never
  /// changes it (FR-ERR-04).
  final DateTime fetchedAt;

  /// `last_updated` of the `station_status` document, if the feed sent it.
  final DateTime? feedUpdatedAt;

  /// Shown set sorted by distance. Empty means "No stations nearby".
  final List<ShownStation> stations;

  /// Time the data is from (srs.md §1, D-045): the older of [fetchedAt] and
  /// [feedUpdatedAt]. A [feedUpdatedAt] later than [fetchedAt] (device clock
  /// behind the server) is ignored. Age and staleness use this time.
  DateTime get dataTime {
    final feed = feedUpdatedAt;
    return feed != null && feed.isBefore(fetchedAt) ? feed : fetchedAt;
  }
}
