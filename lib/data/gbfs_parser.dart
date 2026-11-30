/// Parsing of GBFS 2.3 documents into domain types (FR-DAT-01, FR-DAT-02).
///
/// Pure functions over decoded JSON: no I/O, so they are tested against the
/// real snapshots in `test/fixtures/gbfs/`.
library;

import '../domain/station.dart';

/// The feed is not valid GBFS. Shown as "Service unavailable" (FR-ERR-02).
class GbfsFormatException implements Exception {
  const GbfsFormatException(this.message);

  final String message;

  @override
  String toString() => 'GbfsFormatException: $message';
}

/// URLs of the two feeds the app uses, taken from the discovery document.
class GbfsFeeds {
  const GbfsFeeds({
    required this.stationInformation,
    required this.stationStatus,
  });

  final Uri stationInformation;
  final Uri stationStatus;

  Map<String, Object?> toJson() => {
    'station_information': stationInformation.toString(),
    'station_status': stationStatus.toString(),
  };

  static GbfsFeeds fromJson(Map<String, Object?> json) => GbfsFeeds(
    stationInformation: _httpsUri(json['station_information']),
    stationStatus: _httpsUri(json['station_status']),
  );
}

/// Static data of a station, from `station_information`.
class StationInfo {
  const StationInfo({
    required this.id,
    required this.name,
    required this.location,
    this.isVirtual = false,
  });

  final String id;
  final String name;
  final GeoPoint location;

  /// `is_virtual_station` (D-046).
  final bool isVirtual;
}

/// `station_status`: availability by `station_id` and the document's
/// `last_updated` (D-045).
class StationStatusFeed {
  StationStatusFeed({
    required Map<String, Availability> stations,
    this.lastUpdated,
  }) : stations = Map.unmodifiable(stations);

  final Map<String, Availability> stations;

  /// Null when the document has no usable `last_updated`.
  final DateTime? lastUpdated;
}

/// Reads the feed URLs for [language] from a GBFS 2.x discovery document.
/// Falls back to the first language listed if [language] is missing.
///
/// Only HTTPS URLs are accepted (NFR-SEC-02).
GbfsFeeds parseDiscovery(Object? json, {required String language}) {
  final data = _map(_map(json, 'discovery')['data'], 'discovery.data');
  if (data.isEmpty) throw const GbfsFormatException('discovery has no feeds');
  final lang = _map(data[language] ?? data.values.first, 'discovery.$language');
  final urls = <String, Object?>{
    for (final f in _list(lang['feeds'], 'discovery.feeds'))
      if (f is Map<String, Object?> && f['name'] is String)
        f['name']! as String: f['url'],
  };
  return GbfsFeeds(
    stationInformation: _httpsUri(urls['station_information']),
    stationStatus: _httpsUri(urls['station_status']),
  );
}

/// Reads `station_information`. Entries without a usable id, name or
/// coordinates are skipped (Q-025). A repeated `station_id` keeps its first
/// entry, so a station is never shown twice (Q-026).
List<StationInfo> parseStationInformation(Object? json) {
  final seen = <String>{};
  return [
    for (final s in _stations(json, 'station_information'))
      if (_infoFrom(s) case final StationInfo info)
        if (seen.add(info.id)) info,
  ];
}

/// Reads `station_status`: availability by `station_id` and the document's
/// `last_updated`. Entries without a usable id or counts, or with negative
/// counts, are skipped (Q-025). A repeated `station_id` keeps its first entry
/// (Q-026).
StationStatusFeed parseStationStatus(Object? json) {
  final result = <String, Availability>{};
  for (final s in _stations(json, 'station_status')) {
    if (s['station_id'] case final String id) {
      if (_availabilityFrom(s) case final Availability a) {
        result.putIfAbsent(id, () => a);
      }
    }
  }
  return StationStatusFeed(
    stations: result,
    lastUpdated: _epoch(_map(json, 'station_status')['last_updated']),
  );
}

/// Joins static data and availability by `station_id` (FR-DAT-02). A station
/// missing from [statuses] has no availability, so it is not in service.
List<Station> joinStations(
  Iterable<StationInfo> infos,
  Map<String, Availability> statuses,
) => [
  for (final i in infos)
    Station(
      id: i.id,
      name: i.name,
      location: i.location,
      availability: statuses[i.id],
      isVirtual: i.isVirtual,
    ),
];

StationInfo? _infoFrom(Map<String, Object?> s) {
  final id = s['station_id'];
  final name = s['name'];
  final lat = s['lat'];
  final lon = s['lon'];
  if (id is! String || name is! String || lat is! num || lon is! num) {
    return null;
  }
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  return StationInfo(
    id: id,
    name: name,
    location: GeoPoint(lat.toDouble(), lon.toDouble()),
    isVirtual: s['is_virtual_station'] == true,
  );
}

Availability? _availabilityFrom(Map<String, Object?> s) {
  final bikes = s['num_bikes_available'];
  final docks = s['num_docks_available'];
  final installed = _bool(s['is_installed']);
  final renting = _bool(s['is_renting']);
  // `num_docks_available` may be absent (GBFS allows it for virtual
  // stations, D-047), but not of another type.
  if (bikes is! int || docks is! int? || installed == null || renting == null) {
    return null;
  }
  // GBFS 2.3: counts are non-negative integers.
  if (bikes < 0 || (docks != null && docks < 0)) return null;
  final status = s['status'];
  return Availability(
    bikes: bikes,
    docks: docks,
    isInstalled: installed,
    isRenting: renting,
    status: status is String ? status : null,
    lastReported: _epoch(s['last_reported']),
  );
}

/// POSIX seconds → UTC time. 0, negative or non-integer values read as
/// unknown (BiciMAD's virtual station reports 0, TF-007).
DateTime? _epoch(Object? v) => v is int && v > 0
    ? DateTime.fromMillisecondsSinceEpoch(v * 1000, isUtc: true)
    : null;

/// GBFS 2.x uses JSON booleans; 1.x used 0/1. Accept both.
bool? _bool(Object? v) => switch (v) {
  final bool b => b,
  1 => true,
  0 => false,
  _ => null,
};

Iterable<Map<String, Object?>> _stations(Object? json, String feed) {
  final data = _map(_map(json, feed)['data'], '$feed.data');
  return _list(
    data['stations'],
    '$feed.stations',
  ).whereType<Map<String, Object?>>();
}

Map<String, Object?> _map(Object? v, String what) => v is Map<String, Object?>
    ? v
    : throw GbfsFormatException('$what is not an object');

List<Object?> _list(Object? v, String what) =>
    v is List<Object?> ? v : throw GbfsFormatException('$what is not a list');

Uri _httpsUri(Object? v) {
  final uri = v is String ? Uri.tryParse(v) : null;
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw GbfsFormatException('feed URL missing or not HTTPS: $v');
  }
  return uri;
}
