import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// App and widget name. Not translated.
  ///
  /// In en, this message translates to:
  /// **'BiciRadar'**
  String get appTitle;

  /// Label next to the available bike count (FR-DSP-01). The number is shown separately.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{bike} other{bikes}}'**
  String bikes(int count);

  /// Label next to the free dock count (FR-DSP-01). The number is shown separately.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{free dock} other{free docks}}'**
  String freeDocks(int count);

  /// Refresh control (FR-DSP-09).
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// Data age under 1 minute (FR-DSP-06, D-035).
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get ageNow;

  /// Data age from 1 to 59 minutes (FR-DSP-06, D-035).
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String ageMinutes(int minutes);

  /// Data age of 1 hour or more (FR-DSP-06, D-035).
  ///
  /// In en, this message translates to:
  /// **'{hours} h ago'**
  String ageHours(int hours);

  /// Stale data signal, data older than 15 min (FR-DSP-07).
  ///
  /// In en, this message translates to:
  /// **'Outdated data'**
  String get staleData;

  /// Notice when a refresh fails for lack of connectivity (FR-ERR-01).
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get noConnection;

  /// Notice when the feed fails, times out or is invalid (FR-ERR-02).
  ///
  /// In en, this message translates to:
  /// **'Service unavailable'**
  String get serviceUnavailable;

  /// Notice when no valid location is available (FR-LOC-06).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location'**
  String get locationUnavailable;

  /// No in-service station within the radius (FR-SEL-08). Not an error.
  ///
  /// In en, this message translates to:
  /// **'No stations nearby'**
  String get noStationsNearby;

  /// Widget state without location permission; the whole widget is a button (FR-PER-03).
  ///
  /// In en, this message translates to:
  /// **'Tap to turn on location'**
  String get tapToEnableLocation;

  /// Widget state with only approximate location (FR-PER-04).
  ///
  /// In en, this message translates to:
  /// **'Turn on precise location'**
  String get enablePreciseLocation;

  /// Station row out of service or missing from the feed (FR-DSP-14).
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get stationUnavailable;

  /// Error state when there was never any data, shown with Refresh (FR-ERR-03). Provisional copy (Q-021).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load stations'**
  String get errorNoData;

  /// Data source attribution required by the licence (NFR-LEG-01, D-049). The app links it to the licence.
  ///
  /// In en, this message translates to:
  /// **'Data: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modified'**
  String get dataCredits;

  /// Screen-reader description of a station row (NFR-ACC-02).
  ///
  /// In en, this message translates to:
  /// **'{name}, {bikes} {bikesLabel}, {docks} {docksLabel}, {distance}. Opens the walking route.'**
  String stationRowDescription(
    String name,
    int bikes,
    String bikesLabel,
    int docks,
    String docksLabel,
    String distance,
  );

  /// Screen-reader description of a station row whose feed gives no free-dock count, e.g. a virtual station (NFR-ACC-02, D-047).
  ///
  /// In en, this message translates to:
  /// **'{name}, {bikes} {bikesLabel}, {distance}. Opens the walking route.'**
  String stationRowNoDocksDescription(
    String name,
    int bikes,
    String bikesLabel,
    String distance,
  );

  /// Screen-reader description of an unavailable station row (NFR-ACC-02).
  ///
  /// In en, this message translates to:
  /// **'{name}, unavailable, {distance}. Opens the walking route.'**
  String stationRowUnavailableDescription(String name, String distance);

  /// Screen-reader description of the operator icon (FR-DSP-11, NFR-ACC-02).
  ///
  /// In en, this message translates to:
  /// **'Open the {network} app'**
  String openOperatorApp(String network);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
