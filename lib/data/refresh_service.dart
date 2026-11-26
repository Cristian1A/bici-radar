/// Manual and automatic refresh of the widget data (FR-DAT-*, FR-REF-02,
/// FR-ERR-*).
///
/// Getting the location, scheduling and drawing belong to `lib/platform/`.
/// This service receives a location that is already valid and the current
/// time, so it can be tested without devices or clocks.
library;

import '../domain/distance.dart';
import '../domain/selection.dart';
import '../domain/station.dart';
import '../domain/widget_state.dart';
import 'gbfs_client.dart';
import 'gbfs_parser.dart';
import 'snapshot_store.dart';

/// `station_information` is downloaded again after this long (D-033).
const Duration stationInfoMaxAge = Duration(hours: 24);

/// Whether `station_information` must be downloaded again (FR-DAT-03): no
/// cache, a cache older than 24 h, or a `station_id` in `station_status` that
/// the cache does not know.
bool needsStationInfoRefresh({
  required StationInfoCache? cache,
  required Iterable<String> statusIds,
  required DateTime now,
}) {
  if (cache == null) return true;
  if (now.difference(cache.fetchedAt) > stationInfoMaxAge) return true;
  final known = {for (final i in cache.infos) i.id};
  return statusIds.any((id) => !known.contains(id));
}

class RefreshService {
  RefreshService({
    required this._client,
    required this._store,
    this._distance = const GeodesicDistance(),
    this._radiusMeters = defaultRadiusMeters,
  });

  final GbfsClient _client;
  final SnapshotStore _store;
  final DistanceCalculator _distance;
  final double _radiusMeters;

  /// Manual refresh with a valid [origin] (FR-SEL-09): downloads the data,
  /// selects the stations again and stores the new snapshot (FR-DAT-04).
  ///
  /// On failure the previous snapshot is kept unchanged, with its time
  /// (FR-ERR-04), and the failure is recorded as the notice.
  Future<WidgetData> manualRefresh({
    required int widgetId,
    required GeoPoint origin,
    required WidgetSize size,
    required DateTime now,
  }) async {
    final previous = await _store.readWidget(widgetId);
    try {
      // The discovery document is small: reading it on every manual refresh
      // picks up moved feeds. Automatic refreshes reuse the stored URLs.
      final feeds = await _client.fetchFeeds();
      await _store.writeFeeds(feeds);
      final statuses = await _client.fetchStationStatus(feeds);
      final infos = await _stationInfo(feeds, statuses.keys, now);
      final selection = selectNearest(
        stations: joinStations(infos, statuses),
        origin: origin,
        size: size,
        distance: _distance,
        radiusMeters: _radiusMeters,
      );
      return await _save(
        widgetId,
        WidgetData(snapshot: snapshotFromSelection(selection, fetchedAt: now)),
      );
    } on FeedException catch (e) {
      return _save(
        widgetId,
        WidgetData(snapshot: previous.snapshot, lastFailure: e.failure),
      );
    }
  }

  /// Automatic refresh of every placed widget (FR-REF-02, FR-DAT-05).
  ///
  /// Downloads only `station_status`, once for all widgets, and updates the
  /// availability of each shown set without changing it. Widgets without
  /// stations are left as they are. Returns the new data by widget id.
  Future<Map<int, WidgetData>> automaticRefresh({
    required Iterable<int> widgetIds,
    required DateTime now,
  }) async {
    final current = {
      for (final id in widgetIds) id: await _store.readWidget(id),
    };
    final toUpdate = [
      for (final e in current.entries)
        if (e.value.snapshot?.stations.isNotEmpty ?? false) e.key,
    ];
    if (toUpdate.isEmpty) return current;

    Map<String, Availability>? statuses;
    RefreshFailure? failure;
    try {
      // Feeds are stored by the first manual refresh. Discovery is only read
      // here if that store was lost.
      final feeds = await _store.readFeeds() ?? await _client.fetchFeeds();
      await _store.writeFeeds(feeds);
      statuses = await _client.fetchStationStatus(feeds);
    } on FeedException catch (e) {
      failure = e.failure;
    }

    for (final id in toUpdate) {
      final snapshot = current[id]!.snapshot!;
      current[id] = await _save(
        id,
        statuses == null
            ? WidgetData(snapshot: snapshot, lastFailure: failure)
            : WidgetData(
                snapshot: updateAvailability(
                  snapshot,
                  statuses: statuses,
                  fetchedAt: now,
                ),
              ),
      );
    }
    return current;
  }

  /// No valid location within the wait (FR-LOC-06): the shown set is kept
  /// and the "Couldn't get your location" notice is recorded.
  Future<WidgetData> recordLocationFailure(int widgetId) async {
    final previous = await _store.readWidget(widgetId);
    return _save(
      widgetId,
      WidgetData(
        snapshot: previous.snapshot,
        lastFailure: RefreshFailure.locationUnavailable,
      ),
    );
  }

  Future<List<StationInfo>> _stationInfo(
    GbfsFeeds feeds,
    Iterable<String> statusIds,
    DateTime now,
  ) async {
    final cache = await _store.readStationInfo();
    if (!needsStationInfoRefresh(
      cache: cache,
      statusIds: statusIds,
      now: now,
    )) {
      return cache!.infos;
    }
    final infos = await _client.fetchStationInformation(feeds);
    await _store.writeStationInfo(
      StationInfoCache(fetchedAt: now, infos: infos),
    );
    return infos;
  }

  Future<WidgetData> _save(int widgetId, WidgetData data) async {
    await _store.writeWidget(widgetId, data);
    return data;
  }
}
