import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../../tool/src/gbfs_checks.dart';
import '../../tool/src/metered_client.dart';
import '../data/fixtures.dart';

Object? anomaly(String name) =>
    jsonDecode(File('test/fixtures/gbfs/anomalies/$name').readAsStringSync());

List<Level> levels(List<Finding> f) => [for (final x in f) x.level];

bool has(List<Finding> f, Level level, String text) =>
    f.any((x) => x.level == level && x.message.contains(text));

void main() {
  final now = DateTime.utc(2026, 11, 30, 16, 21);

  group('checkDiscovery', () {
    test('the real discovery passes', () {
      final f = checkDiscovery(fixtureJson('gbfs.json'), language: 'en');
      expect(levels(f), isNot(contains(Level.fail)));
      expect(has(f, Level.ok, 'app parser accepts it'), isTrue);
    });

    test('a missing station feed or an http URL fails', () {
      final f = checkDiscovery({
        'version': '2.3',
        'data': {
          'en': {
            'feeds': [
              {'name': 'station_status', 'url': 'http://x.org/s'},
            ],
          },
        },
      }, language: 'en');
      expect(has(f, Level.fail, '"station_information" missing'), isTrue);
      expect(has(f, Level.fail, 'non-HTTPS'), isTrue);
    });

    test('not an object fails', () {
      expect(levels(checkDiscovery('x', language: 'en')), [Level.fail]);
    });
  });

  group('checkEnvelope', () {
    test('reports the feed age and warns when it is old', () {
      final updated = now.subtract(const Duration(minutes: 6));
      final f = checkEnvelope('station_status', {
        'version': '2.3',
        'ttl': 10,
        'last_updated': updated.millisecondsSinceEpoch ~/ 1000,
      }, now: now);
      expect(has(f, Level.warn, 'last_updated 360 s ago, ttl 10 s'), isTrue);
    });

    test('missing last_updated or ttl fails; other versions warn', () {
      final f = checkEnvelope('x', {'version': '3.0'}, now: now);
      expect(has(f, Level.fail, 'last_updated missing'), isTrue);
      expect(has(f, Level.fail, 'ttl missing'), isTrue);
      expect(has(f, Level.warn, 'GBFS version "3.0"'), isTrue);
    });
  });

  group('station feeds', () {
    test('the real 77-station snapshot passes', () {
      final info = checkStationInformation(
        fixtureJson('station_information.json'),
      );
      expect(levels(info), isNot(contains(Level.fail)));
      expect(has(info, Level.ok, 'reads all 77 stations'), isTrue);
    });

    test('the real anomalies are reported (D-046, D-048)', () {
      final f = checkStationStatus(anomaly('station_status.json'), now: now);
      expect(levels(f), isNot(contains(Level.fail)));
      expect(has(f, Level.warn, '1 with last_reported = 0'), isTrue);
      expect(has(f, Level.warn, 'num_bikes_overflow > 0'), isTrue);
      expect(has(f, Level.warn, 'last_reported older than 60 min'), isTrue);
      expect(has(f, Level.info, 'NOT_IN_SERVICE: 1'), isTrue);
    });

    test('missing required fields fail; skipped entries warn', () {
      final f = checkStationStatus({
        'data': {
          'stations': [
            {'station_id': '1', 'num_bikes_available': -1},
          ],
        },
      }, now: now);
      expect(has(f, Level.fail, 'missing required fields'), isTrue);
      expect(has(f, Level.warn, 'negative counts'), isTrue);
      expect(has(f, Level.warn, 'skips 1 of 1'), isTrue);
    });

    test('repeated ids warn', () {
      final f = checkStationInformation({
        'data': {
          'stations': [
            {'station_id': '1', 'name': 'A', 'lat': 40.4, 'lon': -3.7},
            {'station_id': '1', 'name': 'B', 'lat': 40.4, 'lon': -3.7},
          ],
        },
      });
      expect(has(f, Level.warn, 'repeated station_id'), isTrue);
    });
  });

  group('checkConsistency', () {
    test('the real feeds share their ids', () {
      final f = checkConsistency(
        anomaly('station_information.json'),
        anomaly('station_status.json'),
      );
      expect(has(f, Level.ok, 'same 4 ids'), isTrue);
    });

    test('ids in only one feed and counts over capacity warn', () {
      final f = checkConsistency(
        {
          'data': {
            'stations': [
              {'station_id': 'a', 'capacity': 2},
              {'station_id': 'b'},
            ],
          },
        },
        {
          'data': {
            'stations': [
              {
                'station_id': 'a',
                'num_bikes_available': 2,
                'num_docks_available': 1,
              },
              {'station_id': 'c'},
            ],
          },
        },
      );
      expect(has(f, Level.warn, 'only in station_status: 1 (c)'), isTrue);
      expect(has(f, Level.warn, 'bikes + docks > capacity'), isTrue);
    });
  });

  // Loopback server only: no Internet.
  test(
    'MeteredClient counts gzip bytes on the wire and decodes them',
    () async {
      final body = utf8.encode('{"data": "${'x' * 5000}"}');
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) {
        final gzipped = gzip.encode(body);
        r.response.headers
          ..set('content-encoding', 'gzip')
          ..set('cache-control', 'max-age=15');
        r.response.add(gzipped);
        r.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = MeteredClient();
      addTearDown(client.close);
      final response = await client.get(
        Uri.parse('http://127.0.0.1:${server.port}/feed'),
      );
      expect(response.bodyBytes, body);
      final r = client.records.single;
      expect(r.decodedBytes, body.length);
      expect(r.wireBytes, lessThan(body.length ~/ 10));
      expect(r.headers['cache-control'], 'max-age=15');
    },
  );
}
