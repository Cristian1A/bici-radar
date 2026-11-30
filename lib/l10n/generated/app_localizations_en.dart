// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'BiciRadar';

  @override
  String bikes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'bikes',
      one: 'bike',
    );
    return '$_temp0';
  }

  @override
  String freeDocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'free docks',
      one: 'free dock',
    );
    return '$_temp0';
  }

  @override
  String get refresh => 'Refresh';

  @override
  String get ageNow => 'Now';

  @override
  String ageMinutes(int minutes) {
    return '$minutes min ago';
  }

  @override
  String ageHours(int hours) {
    return '$hours h ago';
  }

  @override
  String get staleData => 'Outdated data';

  @override
  String get noConnection => 'No connection';

  @override
  String get serviceUnavailable => 'Service unavailable';

  @override
  String get locationUnavailable => 'Couldn\'t get your location';

  @override
  String get noStationsNearby => 'No stations nearby';

  @override
  String get tapToEnableLocation => 'Tap to turn on location';

  @override
  String get enablePreciseLocation => 'Turn on precise location';

  @override
  String get stationUnavailable => 'Unavailable';

  @override
  String get errorNoData => 'Couldn\'t load stations';

  @override
  String get dataCredits =>
      'Data: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modified';

  @override
  String stationRowDescription(
    String name,
    int bikes,
    String bikesLabel,
    int docks,
    String docksLabel,
    String distance,
  ) {
    return '$name, $bikes $bikesLabel, $docks $docksLabel, $distance. Opens the walking route.';
  }

  @override
  String stationRowNoDocksDescription(
    String name,
    int bikes,
    String bikesLabel,
    String distance,
  ) {
    return '$name, $bikes $bikesLabel, $distance. Opens the walking route.';
  }

  @override
  String stationRowUnavailableDescription(String name, String distance) {
    return '$name, unavailable, $distance. Opens the walking route.';
  }

  @override
  String openOperatorApp(String network) {
    return 'Open the $network app';
  }
}
