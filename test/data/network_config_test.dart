import 'package:bici_radar/data/network_config.dart';
import 'package:bici_radar/data/gbfs_parser.dart';
import 'package:bici_radar/domain/station.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('network registry (NFR-EXT-01, D-018)', () {
    test('BiciMAD is the only network in the MVP', () {
      expect(networks.map((n) => n.id), ['bicimad']);
    });

    test('AC-17.4 the discovery URL uses HTTPS', () {
      for (final n in networks) {
        expect(n.discoveryUrl.scheme, 'https', reason: n.id);
      }
    });

    test('network ids are unique', () {
      final ids = networks.map((n) => n.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('the BiciMAD area covers its stations', () {
      final infos = parseStationInformation(
        fixtureJson('station_information.json'),
      );
      expect(infos.every((i) => bicimad.area.contains(i.location)), isTrue);
      expect(bicimad.area.contains(const GeoPoint(40.4169, -3.7035)), isTrue);
      expect(bicimad.area.contains(const GeoPoint(41.3874, 2.1686)), isFalse);
    });
  });
}
