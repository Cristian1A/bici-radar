/// Widget state model, srs.md §6 (S1–S8).
///
/// [resolveWidgetState] turns the facts the platform layer knows into the one
/// state the widget must render. Rendering never decides anything itself
/// (architecture skill: separate computing from drawing).
library;

import 'station.dart';

/// Data older than this is stale (D-013, FR-DSP-07).
const Duration staleAfter = Duration(minutes: 15);

/// True when the data is more than 15 min old. Exactly 15 min is not stale
/// yet. Pass [Snapshot.dataTime] as [fetchedAt] (D-045).
bool isStale({required DateTime fetchedAt, required DateTime now}) =>
    now.difference(fetchedAt) > staleAfter;

/// Location permission as seen by the app (FR-LOC-03).
enum LocationPermission { none, approximate, precise }

/// Why the last refresh failed. Each maps to one notice (S6).
enum RefreshFailure {
  /// "No connection" (FR-ERR-01).
  noConnection,

  /// "Service unavailable": HTTP error, > 15 s or unparseable feed (FR-ERR-02).
  serviceUnavailable,

  /// "Couldn't get your location" (FR-LOC-06).
  locationUnavailable,
}

sealed class WidgetState {
  const WidgetState();
}

/// S1 · "Tap to turn on location" (FR-PER-03).
final class NoPermissionState extends WidgetState {
  const NoPermissionState();
}

/// S2 · "Turn on precise location" (FR-PER-04). No stations are shown
/// (AC-04.2).
final class ApproximateLocationState extends WidgetState {
  const ApproximateLocationState();
}

/// S3 · Manual refresh in progress (FR-DSP-10). The previous data, if any,
/// stays visible.
final class LoadingState extends WidgetState {
  const LoadingState({this.previous});

  final Snapshot? previous;
}

/// S4, S5 and S6 · Stations with data age, optionally stale and/or with a
/// notice from the last failed refresh.
final class StationsState extends WidgetState {
  const StationsState({
    required this.snapshot,
    required this.stale,
    this.notice,
  });

  final Snapshot snapshot;

  /// S5 (FR-DSP-07).
  final bool stale;

  /// S6 when not null (FR-ERR-01, FR-ERR-02, FR-LOC-06).
  final RefreshFailure? notice;
}

/// S7 · "No stations nearby" (FR-SEL-08). Not a failure.
final class NoStationsNearbyState extends WidgetState {
  const NoStationsNearbyState({this.notice});

  /// Notice from a later failed refresh, if any (Q-023).
  final RefreshFailure? notice;
}

/// S8 · Error without data, with the Refresh control (FR-ERR-03).
final class ErrorWithoutDataState extends WidgetState {
  const ErrorWithoutDataState({this.failure});

  /// Null when there is no data and no refresh running, without a recorded
  /// failure (e.g. the process died during the first load). See Q-023.
  final RefreshFailure? failure;
}

/// Resolves the state to render. Precedence (Q-023):
///
/// 1. Permission: none → S1, approximate → S2 (D-020, D-022).
/// 2. Manual refresh running → S3, keeping [snapshot] visible.
/// 3. No snapshot → S8.
/// 4. Empty shown set → S7.
/// 5. Otherwise S4/S5, with the S6 notice when [lastFailure] is set.
///
/// [lastFailure] is the failure of the most recent refresh, or null if it
/// succeeded.
WidgetState resolveWidgetState({
  required LocationPermission permission,
  required bool refreshing,
  required Snapshot? snapshot,
  required RefreshFailure? lastFailure,
  required DateTime now,
}) {
  switch (permission) {
    case LocationPermission.none:
      return const NoPermissionState();
    case LocationPermission.approximate:
      return const ApproximateLocationState();
    case LocationPermission.precise:
      break;
  }
  if (refreshing) return LoadingState(previous: snapshot);
  if (snapshot == null) return ErrorWithoutDataState(failure: lastFailure);
  if (snapshot.stations.isEmpty) {
    return NoStationsNearbyState(notice: lastFailure);
  }
  return StationsState(
    snapshot: snapshot,
    stale: isStale(fetchedAt: snapshot.dataTime, now: now),
    notice: lastFailure,
  );
}
