import 'package:bici_radar/data/gbfs_parser.dart';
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
    final statuses = parseStationStatus(fixtureJson('station_status.json'));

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
      final parsed = parseStationStatus(status);
      expect(parsed.keys, ['1']);
      expect(parsed['1']!.isInstalled, isTrue);
      expect(parsed['1']!.isRenting, isFalse);
    });

    test('rejects a feed without a station list', () {
      expect(
        () => parseStationStatus({'data': <String, Object?>{}}),
        throwsA(isA<GbfsFormatException>()),
      );
      expect(
        () => parseStationInformation([]),
        throwsA(isA<GbfsFormatException>()),
      );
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
