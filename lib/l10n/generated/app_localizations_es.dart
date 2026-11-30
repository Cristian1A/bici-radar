// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'BiciRadar';

  @override
  String bikes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'bicis',
      one: 'bici',
    );
    return '$_temp0';
  }

  @override
  String freeDocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'anclajes libres',
      one: 'anclaje libre',
    );
    return '$_temp0';
  }

  @override
  String get refresh => 'Refrescar';

  @override
  String get ageNow => 'Ahora';

  @override
  String ageMinutes(int minutes) {
    return 'hace $minutes min';
  }

  @override
  String ageHours(int hours) {
    return 'hace $hours h';
  }

  @override
  String get staleData => 'Datos antiguos';

  @override
  String get noConnection => 'Sin conexión';

  @override
  String get serviceUnavailable => 'Servicio no disponible';

  @override
  String get locationUnavailable => 'No se pudo obtener la ubicación';

  @override
  String get noStationsNearby => 'Sin estaciones cercanas';

  @override
  String get tapToEnableLocation => 'Toca para activar la ubicación';

  @override
  String get enablePreciseLocation => 'Activa la ubicación precisa';

  @override
  String get stationUnavailable => 'No disponible';

  @override
  String get errorNoData => 'No se pudieron cargar las estaciones';

  @override
  String get dataCredits =>
      'Datos: EMT Madrid (BiciMAD) · CC BY-NC 2.0 · modificados';

  @override
  String stationRowDescription(
    String name,
    int bikes,
    String bikesLabel,
    int docks,
    String docksLabel,
    String distance,
  ) {
    return '$name, $bikes $bikesLabel, $docks $docksLabel, $distance. Abre la ruta a pie.';
  }

  @override
  String stationRowNoDocksDescription(
    String name,
    int bikes,
    String bikesLabel,
    String distance,
  ) {
    return '$name, $bikes $bikesLabel, $distance. Abre la ruta a pie.';
  }

  @override
  String stationRowUnavailableDescription(String name, String distance) {
    return '$name, no disponible, $distance. Abre la ruta a pie.';
  }

  @override
  String openOperatorApp(String network) {
    return 'Abrir la app de $network';
  }
}
