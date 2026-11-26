import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:bici_radar/domain/formatting.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:bici_radar/domain/widget_state.dart';
import 'package:bici_radar/l10n/generated/app_localizations.dart';
import 'package:bici_radar/l10n/language.dart';
import 'package:bici_radar/l10n/widget_text.dart';
import 'package:flutter_test/flutter_test.dart';

final en = stringsFor(const Locale('en'));
final es = stringsFor(const Locale('es'));

ShownStation row({Availability? availability}) => ShownStation(
  id: '1',
  name: '112 - Plaza Elíptica',
  location: const GeoPoint(40.38, -3.72),
  distanceMeters: 244,
  availability: availability,
);

const available = Availability(
  bikes: 8,
  docks: 1,
  isInstalled: true,
  isRenting: true,
  status: 'IN_SERVICE',
);

void main() {
  group('language rule (FR-DSP-13, D-015)', () {
    test('AC-16.1 any Spanish locale is Spanish', () {
      for (final l in const [
        Locale('es'),
        Locale('es', 'MX'),
        Locale('es', 'ES'),
      ]) {
        expect(appLocaleFor(l), spanish, reason: '$l');
      }
    });

    test('AC-16.2 any other language falls back to English', () {
      for (final l in const [
        Locale('en', 'GB'),
        Locale('fr'),
        Locale('ca'),
        Locale('eu'),
      ]) {
        expect(appLocaleFor(l), english, reason: '$l');
      }
    });

    test('the first supported system language wins', () {
      expect(
        resolveAppLocale(const [Locale('fr'), Locale('es')], const []),
        spanish,
      );
      expect(
        resolveAppLocale(const [Locale('ca'), Locale('de')], const []),
        english,
      );
      expect(resolveAppLocale(null, const []), english);
    });
  });

  group('data age (FR-DSP-06, D-035)', () {
    test('AC-12.1 English', () {
      expect(ageText(en, const AgeNow()), 'Now');
      expect(ageText(en, const AgeMinutes(7)), '7 min ago');
      expect(ageText(en, const AgeHours(2)), '2 h ago');
    });

    test('AC-12.1 Spanish', () {
      expect(ageText(es, const AgeNow()), 'Ahora');
      expect(ageText(es, const AgeMinutes(7)), 'hace 7 min');
      expect(ageText(es, const AgeHours(2)), 'hace 2 h');
    });
  });

  test('plural labels', () {
    expect([en.bikes(0), en.bikes(1), en.bikes(2)], ['bikes', 'bike', 'bikes']);
    expect([es.bikes(0), es.bikes(1), es.bikes(2)], ['bicis', 'bici', 'bicis']);
    expect(es.freeDocks(1), 'anclaje libre');
    expect(es.freeDocks(12), 'anclajes libres');
  });

  test('every refresh failure has a notice in both languages', () {
    expect(noticeText(es, RefreshFailure.noConnection), 'Sin conexión');
    expect(
      noticeText(es, RefreshFailure.serviceUnavailable),
      'Servicio no disponible',
    );
    expect(
      noticeText(es, RefreshFailure.locationUnavailable),
      'No se pudo obtener la ubicación',
    );
    for (final f in RefreshFailure.values) {
      expect(noticeText(en, f), isNotEmpty);
      expect(noticeText(en, f), isNot(noticeText(es, f)));
    }
  });

  group('state messages', () {
    test('AC-04.1 AC-04.2 AC-09.1 AC-15.3 states without stations', () {
      expect(
        stateMessage(es, const NoPermissionState()),
        'Toca para activar la ubicación',
      );
      expect(
        stateMessage(es, const ApproximateLocationState()),
        'Activa la ubicación precisa',
      );
      expect(
        stateMessage(es, const NoStationsNearbyState()),
        'Sin estaciones cercanas',
      );
      expect(stateMessage(en, const ErrorWithoutDataState()), isNotEmpty);
    });

    test('states with stations have no main message', () {
      final snap = Snapshot(fetchedAt: DateTime.utc(2026), stations: [row()]);
      expect(
        stateMessage(en, StationsState(snapshot: snap, stale: false)),
        isNull,
      );
      expect(stateMessage(en, const LoadingState()), isNull);
    });
  });

  group('station row description (NFR-ACC-02)', () {
    test('AC-19.1 reads name without prefix, figures and distance', () {
      expect(
        stationRowDescription(en, row(availability: available)),
        'Plaza Elíptica, 8 bikes, 1 free dock, 240 m. Opens the walking route.',
      );
      expect(
        stationRowDescription(es, row(availability: available)),
        'Plaza Elíptica, 8 bicis, 1 anclaje libre, 240 m. Abre la ruta a pie.',
      );
    });

    test('unavailable rows say so', () {
      expect(
        stationRowDescription(es, row()),
        'Plaza Elíptica, no disponible, 240 m. Abre la ruta a pie.',
      );
    });
  });

  test('NFR-I18N-01 Spanish has every English message', () {
    Map<String, Object?> keys(String f) =>
        jsonDecode(File('lib/l10n/$f').readAsStringSync())
            as Map<String, Object?>;
    Set<String> messages(Map<String, Object?> m) => {
      for (final k in m.keys)
        if (!k.startsWith('@')) k,
    };
    expect(messages(keys('app_es.arb')), messages(keys('app_en.arb')));
  });

  test('supported locales are exactly ES and EN', () {
    expect(
      AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet(),
      {'en', 'es'},
    );
  });

  test('distance text is the same in both languages', () {
    expect(formatDistance(1000), '1 km');
  });
}
