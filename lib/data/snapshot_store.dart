/// Local persistence of snapshots, the `station_information` cache and the
/// feed URLs (FR-DAT-03, FR-DAT-04, NFR-REL-01).
///
/// Storage goes through [KeyValueStore], implemented in `lib/platform/` with
/// a plugin and in tests with [MemoryKeyValueStore]. The user's location is
/// never stored (srs.md §5).
library;

import 'dart:convert';

import '../domain/station.dart';
import '../domain/widget_state.dart';
import 'gbfs_parser.dart';

/// Minimal async string storage.
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// In-memory store, for tests and previews.
class MemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Cached `station_information` with its download time (D-033).
class StationInfoCache {
  StationInfoCache({required this.fetchedAt, required List<StationInfo> infos})
    : infos = List.unmodifiable(infos);

  final DateTime fetchedAt;
  final List<StationInfo> infos;
}

/// Feed URLs with the time they were read from discovery (D-044).
class StoredFeeds {
  const StoredFeeds({required this.feeds, required this.discoveredAt});

  final GbfsFeeds feeds;

  /// Data stored before D-044 has no time and reads as the epoch, so the
  /// next manual refresh reads discovery again.
  final DateTime discoveredAt;
}

/// What a widget instance last showed: its snapshot and the failure of its
/// last refresh, if any (S6, S8).
class WidgetData {
  const WidgetData({this.snapshot, this.lastFailure});

  final Snapshot? snapshot;
  final RefreshFailure? lastFailure;
}

/// Typed access to the stored data of one network.
///
/// Corrupt or unreadable entries read as absent: the widget then falls back
/// to fetching again instead of crashing (NFR-REL-01).
class SnapshotStore {
  SnapshotStore(this._kv, {required this.networkId});

  final KeyValueStore _kv;
  final String networkId;

  String get _feedsKey => '$networkId.feeds';
  String get _infoKey => '$networkId.station_information';
  String _widgetKey(int widgetId) => '$networkId.widget.$widgetId';

  Future<StoredFeeds?> readFeeds() => _readJson(_feedsKey, (j) {
    final m = _obj(j);
    final at = m['discovered_at'] as String?;
    return StoredFeeds(
      feeds: GbfsFeeds.fromJson(m),
      discoveredAt: at == null
          ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
          : DateTime.parse(at),
    );
  });

  Future<void> writeFeeds(GbfsFeeds feeds, {required DateTime discoveredAt}) =>
      _kv.write(
        _feedsKey,
        jsonEncode({
          ...feeds.toJson(),
          'discovered_at': discoveredAt.toUtc().toIso8601String(),
        }),
      );

  /// Forgets the feed URLs, as if storage had been cleared.
  Future<void> deleteFeeds() => _kv.delete(_feedsKey);

  Future<StationInfoCache?> readStationInfo() =>
      _readJson(_infoKey, (j) => _infoCacheFromJson(_obj(j)));

  Future<void> writeStationInfo(StationInfoCache cache) =>
      _kv.write(_infoKey, jsonEncode(_infoCacheToJson(cache)));

  Future<WidgetData> readWidget(int widgetId) async =>
      await _readJson(_widgetKey(widgetId), (j) => _widgetFromJson(_obj(j))) ??
      const WidgetData();

  Future<void> writeWidget(int widgetId, WidgetData data) =>
      _kv.write(_widgetKey(widgetId), jsonEncode(_widgetToJson(data)));

  /// Called when a widget is removed from the home screen.
  Future<void> deleteWidget(int widgetId) => _kv.delete(_widgetKey(widgetId));

  Future<T?> _readJson<T>(String key, T Function(Object? json) decode) async {
    final raw = await _kv.read(key);
    if (raw == null) return null;
    try {
      return decode(jsonDecode(raw));
    } on Object {
      return null;
    }
  }
}

// --- JSON mapping -----------------------------------------------------------

Map<String, Object?> _obj(Object? v) => v! as Map<String, Object?>;

Map<String, Object?> _point(GeoPoint p) => {'lat': p.lat, 'lon': p.lon};

GeoPoint _pointFrom(Object? v) {
  final m = _obj(v);
  return GeoPoint((m['lat']! as num).toDouble(), (m['lon']! as num).toDouble());
}

Map<String, Object?> _infoCacheToJson(StationInfoCache c) => {
  'fetched_at': c.fetchedAt.toUtc().toIso8601String(),
  'stations': [
    for (final i in c.infos)
      {
        'id': i.id,
        'name': i.name,
        'location': _point(i.location),
        if (i.isVirtual) 'virtual': true,
      },
  ],
};

StationInfoCache _infoCacheFromJson(Map<String, Object?> m) => StationInfoCache(
  fetchedAt: DateTime.parse(m['fetched_at']! as String),
  infos: [
    for (final s in m['stations']! as List<Object?>)
      StationInfo(
        id: _obj(s)['id']! as String,
        name: _obj(s)['name']! as String,
        location: _pointFrom(_obj(s)['location']),
        isVirtual: _obj(s)['virtual'] == true,
      ),
  ],
);

Map<String, Object?>? _availabilityToJson(Availability? a) => a == null
    ? null
    : {
        'bikes': a.bikes,
        'docks': a.docks,
        'is_installed': a.isInstalled,
        'is_renting': a.isRenting,
        'status': a.status,
        if (a.lastReported case final t?)
          'last_reported': t.toUtc().toIso8601String(),
      };

Availability? _availabilityFrom(Object? v) {
  if (v == null) return null;
  final m = _obj(v);
  return Availability(
    bikes: m['bikes']! as int,
    docks: m['docks'] as int?,
    isInstalled: m['is_installed']! as bool,
    isRenting: m['is_renting']! as bool,
    status: m['status'] as String?,
    lastReported: switch (m['last_reported']) {
      final String t => DateTime.parse(t),
      _ => null,
    },
  );
}

Map<String, Object?> _widgetToJson(WidgetData d) => {
  'last_failure': d.lastFailure?.name,
  'snapshot': d.snapshot == null
      ? null
      : {
          'fetched_at': d.snapshot!.fetchedAt.toUtc().toIso8601String(),
          if (d.snapshot!.feedUpdatedAt case final t?)
            'feed_updated_at': t.toUtc().toIso8601String(),
          'stations': [
            for (final s in d.snapshot!.stations)
              {
                'id': s.id,
                'name': s.name,
                'location': _point(s.location),
                'distance_m': s.distanceMeters,
                'availability': _availabilityToJson(s.availability),
                if (s.isVirtual) 'virtual': true,
                if (s.silent) 'silent': true,
              },
          ],
        },
};

WidgetData _widgetFromJson(Map<String, Object?> m) {
  final failure = m['last_failure'] as String?;
  final snap = m['snapshot'] as Map<String, Object?>?;
  return WidgetData(
    lastFailure: failure == null ? null : RefreshFailure.values.byName(failure),
    snapshot: snap == null
        ? null
        : Snapshot(
            fetchedAt: DateTime.parse(snap['fetched_at']! as String),
            feedUpdatedAt: switch (snap['feed_updated_at']) {
              final String t => DateTime.parse(t),
              _ => null,
            },
            stations: [
              for (final s in snap['stations']! as List<Object?>)
                ShownStation(
                  id: _obj(s)['id']! as String,
                  name: _obj(s)['name']! as String,
                  location: _pointFrom(_obj(s)['location']),
                  distanceMeters: (_obj(s)['distance_m']! as num).toDouble(),
                  availability: _availabilityFrom(_obj(s)['availability']),
                  isVirtual: _obj(s)['virtual'] == true,
                  silent: _obj(s)['silent'] == true,
                ),
            ],
          ),
  );
}
