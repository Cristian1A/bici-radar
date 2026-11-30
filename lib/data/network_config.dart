/// Registry of bike networks (NFR-EXT-01, D-018).
///
/// Everything network-specific lives here. Adding another GBFS network (e.g.
/// BiciNRivas, TF-005) must only require adding one entry.
library;

import '../domain/station.dart';

/// Rectangle in decimal degrees, used to tell which network covers a point.
class GeoBounds {
  const GeoBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  final double south;
  final double west;
  final double north;
  final double east;

  bool contains(GeoPoint p) =>
      p.lat >= south && p.lat <= north && p.lon >= west && p.lon <= east;
}

/// One public bike network (srs.md §1 "Network", §5).
class NetworkConfig {
  const NetworkConfig({
    required this.id,
    required this.name,
    required this.discoveryUrl,
    required this.area,
    required this.feedLanguage,
    this.operatorAppPackage,
  });

  /// Stable identifier, used as a storage key.
  final String id;

  /// Display name of the network.
  final String name;

  /// GBFS discovery document (`gbfs.json`) (FR-DAT-01).
  final Uri discoveryUrl;

  /// Area covered by the network's stations.
  final GeoBounds area;

  /// Language key of the discovery document to read the feeds from.
  final String feedLanguage;

  /// Android package of the operator's app (FR-INT-04, D-019). Null until it
  /// is confirmed (Q-025).
  final String? operatorAppPackage;
}

/// BiciMAD, Madrid (TF-001). The only network in the MVP.
final bicimad = NetworkConfig(
  id: 'bicimad',
  name: 'BiciMAD',
  // Discovery URL published by EMT Madrid (MobilityLabs) in its open-data
  // catalogue, under CC BY-NC 2.0 (D-044, D-049). The datos.madrid.es entry
  // redirects here twice and costs 3-10 s (TF-007).
  discoveryUrl: Uri.parse(
    'https://madrid.publicbikesystem.net/customer/gbfs/v2/gbfs.json',
  ),
  // Station coordinates on 2026-11-26 (679 stations): lat 40.333–40.516,
  // lon -3.816 to -3.549, plus about 1 km of margin.
  area: const GeoBounds(south: 40.32, west: -3.83, north: 40.53, east: -3.53),
  feedLanguage: 'en',
);

/// All configured networks.
final List<NetworkConfig> networks = List.unmodifiable([bicimad]);
