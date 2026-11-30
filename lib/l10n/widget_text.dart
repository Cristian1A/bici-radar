/// Turns domain values into localized widget text (NFR-I18N-01).
///
/// The domain decides *what* to show (age, notice, state); this file only
/// decides *how it reads* in each language.
library;

import '../domain/formatting.dart';
import '../domain/station.dart';
import '../domain/widget_state.dart';
import 'generated/app_localizations.dart';

/// "Now", "7 min ago", "2 h ago" (FR-DSP-06).
String ageText(AppLocalizations l, DataAge age) => switch (age) {
  AgeNow() => l.ageNow,
  AgeMinutes(:final minutes) => l.ageMinutes(minutes),
  AgeHours(:final hours) => l.ageHours(hours),
};

/// Notice of a failed refresh (FR-ERR-01, FR-ERR-02, FR-LOC-06).
String noticeText(AppLocalizations l, RefreshFailure failure) =>
    switch (failure) {
      RefreshFailure.noConnection => l.noConnection,
      RefreshFailure.serviceUnavailable => l.serviceUnavailable,
      RefreshFailure.locationUnavailable => l.locationUnavailable,
    };

/// Main message of the states that show no station list, or null for the
/// states that do (S3 with data, S4–S6).
String? stateMessage(AppLocalizations l, WidgetState state) => switch (state) {
  NoPermissionState() => l.tapToEnableLocation,
  ApproximateLocationState() => l.enablePreciseLocation,
  NoStationsNearbyState() => l.noStationsNearby,
  ErrorWithoutDataState() => l.errorNoData,
  LoadingState() || StationsState() => null,
};

/// Screen-reader description of a station row (NFR-ACC-02).
String stationRowDescription(AppLocalizations l, ShownStation s) {
  final name = displayName(s.name);
  final distance = formatDistance(s.distanceMeters);
  final a = s.availability;
  if (s.isUnavailable || a == null) {
    return l.stationRowUnavailableDescription(name, distance);
  }
  final docks = a.docks;
  if (docks == null) {
    return l.stationRowNoDocksDescription(
      name,
      a.bikes,
      l.bikes(a.bikes),
      distance,
    );
  }
  return l.stationRowDescription(
    name,
    a.bikes,
    l.bikes(a.bikes),
    docks,
    l.freeDocks(docks),
    distance,
  );
}
