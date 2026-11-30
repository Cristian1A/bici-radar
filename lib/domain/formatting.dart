/// Display rules that do not depend on the language. Localized text is built
/// from these values in `lib/l10n/` (NFR-I18N-01).
library;

final RegExp _numericPrefix = RegExp(r'^\s*\d+\s*-\s*');

/// Station name without the feed's numeric prefix: `"2 - Metro Callao"` →
/// `"Metro Callao"` (FR-DSP-03, D-032). Names without the prefix are returned
/// trimmed. If stripping would leave nothing, the raw name is kept.
String displayName(String feedName) {
  final stripped = feedName.replaceFirst(_numericPrefix, '').trim();
  return stripped.isEmpty ? feedName.trim() : stripped;
}

/// Distance rounded to 10 m: `"240 m"`, and `"1 km"` for 1,000 m
/// (FR-DSP-04, D-021). Halves round up (245 m → `"250 m"`).
///
/// Only distances within the default 1 km radius have a defined format
/// (Q-023): larger values throw an [ArgumentError].
String formatDistance(double meters) {
  if (meters.isNaN || meters < 0) {
    throw ArgumentError.value(
      meters,
      'meters',
      'must be a non-negative number',
    );
  }
  final rounded = (meters / 10).round() * 10;
  if (rounded < 1000) return '$rounded m';
  if (rounded == 1000) return '1 km';
  throw ArgumentError.value(
    meters,
    'meters',
    'no display format defined beyond 1 km (Q-023)',
  );
}

/// Age of the snapshot, to be localized as "Now", "N min ago" or "N h ago"
/// (FR-DSP-06, D-035).
sealed class DataAge {
  const DataAge();
}

/// Less than 1 minute old.
final class AgeNow extends DataAge {
  const AgeNow();

  @override
  bool operator ==(Object other) => other is AgeNow;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'AgeNow()';
}

/// From 1 to 59 whole minutes old.
final class AgeMinutes extends DataAge {
  const AgeMinutes(this.minutes);

  final int minutes;

  @override
  bool operator ==(Object other) =>
      other is AgeMinutes && other.minutes == minutes;

  @override
  int get hashCode => minutes.hashCode;

  @override
  String toString() => 'AgeMinutes($minutes)';
}

/// One hour or more, in whole hours.
final class AgeHours extends DataAge {
  const AgeHours(this.hours);

  final int hours;

  @override
  bool operator ==(Object other) => other is AgeHours && other.hours == hours;

  @override
  int get hashCode => hours.hashCode;

  @override
  String toString() => 'AgeHours($hours)';
}

/// Relative age of data fetched at [fetchedAt], seen at [now]. Pass
/// `Snapshot.dataTime`, not the download time (D-045).
///
/// Whole units, rounded down. A [fetchedAt] in the future (device clock
/// changed) counts as "Now".
DataAge dataAge({required DateTime fetchedAt, required DateTime now}) {
  final elapsed = now.difference(fetchedAt);
  if (elapsed < const Duration(minutes: 1)) return const AgeNow();
  if (elapsed < const Duration(hours: 1)) return AgeMinutes(elapsed.inMinutes);
  return AgeHours(elapsed.inHours);
}
