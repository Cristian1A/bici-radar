/// Language selection (FR-DSP-13, D-015).
library;

import 'dart:ui' show Locale;

import 'generated/app_localizations.dart';

const Locale spanish = Locale('es');
const Locale english = Locale('en');

/// Spanish if the system language is Spanish (any region), English
/// otherwise (D-015).
Locale appLocaleFor(Locale system) =>
    system.languageCode == 'es' ? spanish : english;

/// Strings for the system language, usable without a BuildContext (e.g. when
/// the widget is drawn from a background refresh).
AppLocalizations stringsFor(Locale system) =>
    lookupAppLocalizations(appLocaleFor(system));

/// For `MaterialApp.localeListResolutionCallback`: the first supported
/// system language wins; English if none.
Locale resolveAppLocale(List<Locale>? system, Iterable<Locale> _) {
  for (final l in system ?? const <Locale>[]) {
    if (l.languageCode == 'es' || l.languageCode == 'en') {
      return appLocaleFor(l);
    }
  }
  return english;
}
