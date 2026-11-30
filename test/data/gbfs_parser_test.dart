import 'dart:convert';
import 'dart:io';

import 'package:bici_radar/data/gbfs_parser.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('parseDiscovery (FR-DAT-01)', () {
    test('reads the station feeds of the requested language', () {
      final feeds = parseDiscovery(fixtureJson('gbfs.json'), language: 'en');
      expect(
        feeds.stationStatus.toString(),
        'https://madrid.publicbikesystem.net/customer/gbfs/v2/en/station_status',
      );
      expect(
        feeds.stationInformation.path,
        endsWith('/en/station_information'),
      );
    });

    test('falls back to the first language listed', () {
      final feeds = parseDiscovery(fixtureJson('gbfs.json'), language: 'xx');
      expect(feeds.stationStatus.scheme, 'https');
    });

    test('AC-17.4 rejects non-HTTPS feed URLs (NFR-SEC-02)', () {
      final doc = {
        'data': {
          'en': {
            'feeds': [
              {'name': 'station_information', 'url': 'http://x.test/info'},
              {'name': 'station_status', 'url': 'https://x.test/status'},
            ],
          },
        },
      };
      expect(
        () => parseDiscovery(doc, language: 'en'),
        throwsA(isA<GbfsFormatException>()),
      );
    });

    test('rejects documents without the station feeds', () {
      for (final doc in <Object?>[
        null,
        'nope',
        {'data': <String, Object?>{}},
        {
          'data': {
            'en': {'feeds': <Object?>[]},
          },
        },
      ]) {
        expect(
          () => parseDiscovery(doc, language: 'en'),
          throwsA(isA<GbfsFormatException>()),
          reason: '$doc',
        );
      }
    });
  });

  group('station feeds (FR-DAT-02)', () {
    final infos = parseStationInformation(
      fixtureJson('station_information.json'),
    );
    final statuses = _statuses(fixtureJson('station_status.json'));

    test('parses every station of the real snapshot', () {
      expect(infos, hasLength(77));
      expect(statuses, hasLength(77));
    });

    test('keeps the raw feed name and coordinates', () {
      final callao = infos.singleWhere((i) => i.id == '1406');
      expect(callao.name, '2 - Metro Callao');
      expect(callao.location.lat, closeTo(40.4204, 1e-4));
      expect(callao.location.lon, closeTo(-3.70569, 1e-4));
    });

    test('reads availability and service flags', () {
      final a = statuses['1406']!;
      expect(a.bikes, 8);
      expect(a.docks, 16);
      expect(a.inService, isTrue);
      expect(statuses.values.where((a) => a.inService), hasLength(66));
    });

    test('joins both feeds by station_id', () {
      final stations = joinStations(infos, statuses);
      expect(stations, hasLength(77));
      final callao = stations.singleWhere((s) => s.id == '1406');
      expect(callao.availability!.bikes, 8);
    });

    test('a station missing from station_status has no availability', () {
      final stations = joinStations(infos, const {});
      expect(stations.every((s) => s.availability == null), isTrue);
      expect(stations.any((s) => s.inService), isFalse);
    });

    test('skips malformed entries and keeps the rest (Q-025)', () {
      final info = {
        'data': {
          'stations': [
            {'station_id': '1', 'name': 'Ok', 'lat': 40.4, 'lon': -3.7},
            {'station_id': '2', 'name': 'No coords'},
            {'station_id': 3, 'name': 'Numeric id', 'lat': 40.4, 'lon': -3.7},
            {'station_id': '4', 'name': 'Bad lat', 'lat': 140, 'lon': -3.7},
            'not an object',
          ],
        },
      };
      expect([for (final i in parseStationInformation(info)) i.id], ['1']);

      final status = {
        'data': {
          'stations': [
            {
              'station_id': '1',
              'num_bikes_available': 2,
              'num_docks_available': 3,
              'is_installed': 1,
              'is_renting': 0,
              'status': 'IN_SERVICE',
            },
            {'station_id': '2', 'num_bikes_available': 2},
          ],
        },
      };
      final parsed = _statuses(status);
      expect(parsed.keys, ['1']);
      expect(parsed['1']!.isInstalled, isTrue);
      expect(parsed['1']!.isRenting, isFalse);
    });

    test('rejects a feed without a station list', () {
      expect(
        () => _statuses({'data': <String, Object?>{}}),
        throwsA(isA<GbfsFormatException>()),
      );
      expect(
        () => parseStationInformation([]),
        throwsA(isA<GbfsFormatException>()),
      );
    });
  });

  group('edge cases (GBFS 2.3)', () {
    Map<String, Object?> statusDoc(List<Object?> stations) => {
      'data': {'stations': stations},
    };
    Map<String, Object?> status(String id, {int bikes = 2, int docks = 3}) => {
      'station_id': id,
      'num_bikes_available': bikes,
      'num_docks_available': docks,
      'is_installed': true,
      'is_renting': true,
      'status': 'IN_SERVICE',
    };

    test('a document that is not an object is a format error', () {
      for (final doc in <Object?>[null, 'text', 3, <Object?>[]]) {
        expect(
          () => _statuses(doc),
          throwsA(isA<GbfsFormatException>()),
          reason: '$doc',
        );
        expect(
          () => parseStationInformation(doc),
          throwsA(isA<GbfsFormatException>()),
          reason: '$doc',
        );
        expect(
          () => parseDiscovery(doc, language: 'en'),
          throwsA(isA<GbfsFormatException>()),
          reason: '$doc',
        );
      }
    });

    test('data or stations of the wrong type are a format error', () {
      for (final doc in <Object?>[
        {'data': null},
        {'data': <Object?>[]},
        {
          'data': {'stations': null},
        },
        {
          'data': {'stations': <String, Object?>{}},
        },
      ]) {
        expect(
          () => _statuses(doc),
          throwsA(isA<GbfsFormatException>()),
          reason: '$doc',
        );
      }
    });

    test('Q-025 negative counts are malformed and skipped', () {
      final parsed = _statuses(
        statusDoc([
          status('1', bikes: -1),
          status('2', docks: -3),
          status('3'),
        ]),
      );
      expect(parsed.keys, ['3']);
    });

    test('Q-025 non-integer counts and unknown booleans are skipped', () {
      final parsed = _statuses(
        statusDoc([
          {...status('1'), 'num_bikes_available': 2.5},
          {...status('2'), 'num_docks_available': '3'},
          {...status('3'), 'is_installed': 'yes'},
          {...status('4'), 'is_renting': null},
          status('5'),
        ]),
      );
      expect(parsed.keys, ['5']);
    });

    test('Q-026 a repeated station_id keeps the first entry', () {
      final parsed = _statuses(
        statusDoc([status('1', bikes: 7), status('1', bikes: 0)]),
      );
      expect(parsed['1']!.bikes, 7);

      final infos = parseStationInformation({
        'data': {
          'stations': [
            {'station_id': '1', 'name': 'First', 'lat': 40.4, 'lon': -3.7},
            {'station_id': '1', 'name': 'Second', 'lat': 40.5, 'lon': -3.6},
          ],
        },
      });
      expect([for (final i in infos) i.name], ['First']);
    });

    test('D-047 without the status field, the GBFS flags decide', () {
      final parsed = _statuses(
        statusDoc([
          {...status('1')}..remove('status'),
          {...status('2'), 'is_renting': false}..remove('status'),
          {...status('3'), 'status': 'NOT_IN_SERVICE'},
        ]),
      );
      expect(parsed['1']!.status, isNull);
      expect(parsed['1']!.inService, isTrue);
      expect(parsed['2']!.inService, isFalse);
      expect(parsed['3']!.inService, isFalse, reason: 'status still applies');
    });

    test('D-047 num_docks_available may be absent, not of another type', () {
      final parsed = _statuses(
        statusDoc([
          {...status('1')}..remove('num_docks_available'),
          {...status('2'), 'num_docks_available': '3'},
        ]),
      );
      expect(parsed.keys, ['1']);
      expect(parsed['1']!.docks, isNull);
    });

    test('D-045 reads the document last_updated', () {
      final feed = parseStationStatus({
        'last_updated': 1796055644,
        'data': {
          'stations': [status('1')],
        },
      });
      expect(feed.lastUpdated, DateTime.utc(2026, 11, 30, 16, 20, 44));
      expect(parseStationStatus(statusDoc([])).lastUpdated, isNull);
      expect(
        parseStationStatus({'last_updated': 'x', ...statusDoc([])}).lastUpdated,
        isNull,
      );
    });

    test('D-046 last_reported: seconds → UTC time; 0 or missing → unknown', () {
      final parsed = _statuses(
        statusDoc([
          {...status('1'), 'last_reported': 1796051329},
          {...status('2'), 'last_reported': 0},
          status('3'),
        ]),
      );
      expect(parsed['1']!.lastReported, DateTime.utc(2026, 11, 30, 15, 8, 49));
      expect(parsed['2']!.lastReported, isNull);
      expect(parsed['3']!.lastReported, isNull);
    });

    test('Q-026 a feed whose entries are all malformed parses as empty', () {
      // Provisional: an all-invalid feed is not a format error, so it reads
      // as "No stations nearby". See Q-026 (d).
      expect(_statuses(statusDoc(['x', 1, null])), isEmpty);
    });

    test('extra and unknown fields are ignored', () {
      final parsed = _statuses(
        statusDoc([
          {
            ...status('1'),
            'vehicle_types_available': <Object?>[],
            'traffic': null,
            'num_bikes_overflow': 4,
          },
        ]),
      );
      expect(parsed['1']!.bikes, 2);
    });

    group('real anomalies from 2026-11-30 (TF-007)', () {
      Object? anomaly(String name) => jsonDecode(
        File('test/fixtures/gbfs/anomalies/$name').readAsStringSync(),
      );
      late Map<String, Availability> statuses;
      late List<StationInfo> infos;
      setUp(() {
        statuses = _statuses(anomaly('station_status.json'));
        infos = parseStationInformation(anomaly('station_information.json'));
      });

      test('every real entry parses, ids match across feeds', () {
        expect(statuses.keys.toSet(), {'1406', '1428', '1975', '2477'});
        expect({for (final i in infos) i.id}, statuses.keys.toSet());
      });

      test('a station not in service is excluded (FR-SEL-01)', () {
        expect(statuses['1428']!.inService, isFalse);
      });

      test(
        'AC-06.6 overflow bikes are not counted: the station shows 0 bikes',
        () {
          // 1975 has num_bikes_available 0 and num_bikes_overflow 1.
          expect(statuses['1975']!.bikes, 0);
          expect(statuses['1975']!.inService, isTrue);
        },
      );

      test(
        'D-046 the virtual station is flagged; last_reported 0 is unknown',
        () {
          expect(statuses['2477']!.lastReported, isNull);
          expect(statuses['2477']!.inService, isTrue);
          expect(infos.firstWhere((i) => i.id == '2477').isVirtual, isTrue);
          expect(infos.firstWhere((i) => i.id == '1406').isVirtual, isFalse);
        },
      );

      test('D-046 a station silent for more than 60 min is not selectable', () {
        final stations = {
          for (final s in joinStations(infos, statuses)) s.id: s,
        };
        // 1975 last reported at 2026-11-30 15:08:49 UTC.
        final at60 = DateTime.utc(2026, 11, 30, 16, 8, 49);
        expect(stations['1975']!.isSelectableAt(at60), isTrue);
        expect(
          stations['1975']!.isSelectableAt(
            at60.add(const Duration(seconds: 1)),
          ),
          isFalse,
        );
        // The virtual station is exempt, whatever the time.
        expect(stations['2477']!.isSelectableAt(DateTime.utc(2030)), isTrue);
      });
    });
  });

  test('GbfsFeeds survives a JSON round trip', () {
    final feeds = GbfsFeeds(
      stationInformation: Uri.parse('https://x.test/info'),
      stationStatus: Uri.parse('https://x.test/status'),
    );
    final back = GbfsFeeds.fromJson(feeds.toJson());
    expect(back.stationInformation, feeds.stationInformation);
    expect(back.stationStatus, feeds.stationStatus);
  });
}

Map<String, Availability> _statuses(Object? json) =>
    parseStationStatus(json).stations;
