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

/// A manual refresh reads the discovery document again after this long
/// (FR-DAT-07, D-044).
const Duration discoveryMaxAge = Duration(hours: 24);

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
  /// On failure the stored snapshot is kept unchanged, with its time
  /// (FR-ERR-04), and the failure is recorded as the notice. The snapshot is
  /// read again at that point, so data written meanwhile by an automatic
  /// refresh is not reverted.
  ///
  /// Any unexpected exception is recorded as "Service unavailable" (Q-026).
  /// Errors (programming bugs) are recorded the same way and then rethrown,
  /// so crash reporting still sees them.
  Future<WidgetData> manualRefresh({
    required int widgetId,
    required GeoPoint origin,
    required WidgetSize size,
    required DateTime now,
  }) async {
    try {
      // Stored feed URLs are reused; discovery is read only when they are
      // missing, older than 24 h or a feed has moved (FR-DAT-06/07, D-044).
      final feeds = await _FeedUrls.resolve(this, now, maxAge: discoveryMaxAge);
      final status = await feeds.fetch(_client.fetchStationStatus);
      final infos = await _stationInfo(feeds, status.stations.keys, now);
      final selection = selectNearest(
        stations: joinStations(infos, status.stations),
        origin: origin,
        size: size,
        now: now,
        distance: _distance,
        radiusMeters: _radiusMeters,
      );
      return await _save(
        widgetId,
        WidgetData(
          snapshot: snapshotFromSelection(
            selection,
            fetchedAt: now,
            feedUpdatedAt: status.lastUpdated,
          ),
        ),
      );
    } on FeedException catch (e) {
      return _recordFailure(widgetId, e.failure);
    } on Exception {
      return _recordFailure(widgetId, RefreshFailure.serviceUnavailable);
    } on Error {
      await _recordFailure(widgetId, RefreshFailure.serviceUnavailable);
      rethrow;
    }
  }

  /// Automatic refresh of every placed widget (FR-REF-02, FR-DAT-05).
  ///
  /// Downloads only `station_status`, once for all widgets, and updates the
  /// availability of each shown set without changing it. Widgets without
  /// stations are left as they are. Returns the stored data by widget id.
  ///
  /// The download can take seconds. A widget whose snapshot changed in the
  /// meantime (a manual refresh finished, or another automatic refresh) is
  /// left untouched: an older refresh never overwrites a newer one (F-04,
  /// FR-SEL-09). The store has no transactions, so a write landing between
  /// the final read and the write of one widget is still possible; that
  /// window is a few milliseconds instead of the whole download.
  ///
  /// Unexpected exceptions are handled as in [manualRefresh].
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

    StationStatusFeed? status;
    RefreshFailure? failure;
    (Error, StackTrace)? error;
    try {
      // Feeds are stored by the first manual refresh. Discovery is only read
      // here if that store was lost or the feed has moved (FR-DAT-07).
      final feeds = await _FeedUrls.resolve(this, now);
      status = await feeds.fetch(_client.fetchStationStatus);
    } on FeedException catch (e) {
      failure = e.failure;
    } on Exception {
      failure = RefreshFailure.serviceUnavailable;
    } on Error catch (e, stack) {
      failure = RefreshFailure.serviceUnavailable;
      error = (e, stack);
    }

    for (final id in toUpdate) {
      final read = current[id]!.snapshot!;
      current[id] = await _saveIfUnchanged(
        id,
        read,
        status == null
            ? WidgetData(snapshot: read, lastFailure: failure)
            : WidgetData(
                snapshot: updateAvailability(
                  read,
                  statuses: status.stations,
                  fetchedAt: now,
                  feedUpdatedAt: status.lastUpdated,
                ),
              ),
      );
    }
    if (error case (final e, final stack)) Error.throwWithStackTrace(e, stack);
    return current;
  }

  /// No valid location within the wait (FR-LOC-06): the shown set is kept
  /// and the "Couldn't get your location" notice is recorded.
  Future<WidgetData> recordLocationFailure(int widgetId) =>
      _recordFailure(widgetId, RefreshFailure.locationUnavailable);

  Future<List<StationInfo>> _stationInfo(
    _FeedUrls feeds,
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
    final infos = await feeds.fetch(_client.fetchStationInformation);
    await _store.writeStationInfo(
      StationInfoCache(fetchedAt: now, infos: infos),
    );
    return infos;
  }

  Future<WidgetData> _save(int widgetId, WidgetData data) async {
    await _store.writeWidget(widgetId, data);
    return data;
  }

  /// Keeps the stored snapshot, whatever it is now, and records [failure].
  Future<WidgetData> _recordFailure(
    int widgetId,
    RefreshFailure failure,
  ) async {
    final stored = await _store.readWidget(widgetId);
    return _save(
      widgetId,
      WidgetData(snapshot: stored.snapshot, lastFailure: failure),
    );
  }

  /// Writes [data] only if the widget still holds the snapshot [read] at the
  /// start of the refresh; otherwise returns what is stored now.
  Future<WidgetData> _saveIfUnchanged(
    int widgetId,
    Snapshot read,
    WidgetData data,
  ) async {
    final stored = await _store.readWidget(widgetId);
    if (!_sameSnapshot(stored.snapshot, read)) return stored;
    return _save(widgetId, data);
  }
}

/// Same refresh: same fetch time and same shown set, in order.
bool _sameSnapshot(Snapshot? a, Snapshot b) {
  if (a == null || a.fetchedAt != b.fetchedAt) return false;
  if (a.stations.length != b.stations.length) return false;
  for (var i = 0; i < a.stations.length; i++) {
    if (a.stations[i].id != b.stations[i].id) return false;
  }
  return true;
}

/// The feed URLs used by one refresh (FR-DAT-06 to FR-DAT-08, D-044).
///
/// Stored URLs are reused. Discovery is read when there are none, when they
/// are older than `maxAge` (manual refresh only), or once per refresh when a
/// feed answers as if it had moved ([FeedException.feedMoved]: HTTP 404 or an
/// invalid document); the feed is then retried with the new URLs. Server
/// errors, timeouts and lost connections never trigger discovery. If reading
/// discovery fails while older URLs exist, they are kept.
class _FeedUrls {
  _FeedUrls._(this._service, this._now, this._feeds, {required bool fresh})
    : _rediscovered = fresh;

  final RefreshService _service;
  final DateTime _now;
  GbfsFeeds _feeds;
  bool _rediscovered;

  static Future<_FeedUrls> resolve(
    RefreshService service,
    DateTime now, {
    Duration? maxAge,
  }) async {
    final stored = await service._store.readFeeds();
    final expired =
        stored != null &&
        maxAge != null &&
        now.difference(stored.discoveredAt) > maxAge;
    if (stored != null && !expired) {
      return _FeedUrls._(service, now, stored.feeds, fresh: false);
    }
    try {
      final feeds = await _discover(service, now);
      return _FeedUrls._(service, now, feeds, fresh: true);
    } on FeedException {
      if (stored == null) rethrow;
      return _FeedUrls._(service, now, stored.feeds, fresh: false);
    }
  }

  static Future<GbfsFeeds> _discover(
    RefreshService service,
    DateTime now,
  ) async {
    final feeds = await service._client.fetchFeeds();
    await service._store.writeFeeds(feeds, discoveredAt: now);
    return feeds;
  }

  Future<T> fetch<T>(Future<T> Function(GbfsFeeds feeds) download) async {
    try {
      return await download(_feeds);
    } on FeedException catch (e) {
      if (!e.feedMoved || _rediscovered) rethrow;
      _rediscovered = true;
      _feeds = await _discover(_service, _now);
      return download(_feeds);
    }
  }
}
