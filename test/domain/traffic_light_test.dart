import 'package:bici_radar/domain/traffic_light.dart';
import 'package:test/test.dart';

void main() {
  group('trafficLight (FR-DSP-05, D-006)', () {
    test('AC-08.1 zero bikes is red', () {
      expect(trafficLight(bikes: 0), TrafficLight.red);
    });

    test('AC-08.2 one to three bikes is orange', () {
      for (final n in [1, 2, 3]) {
        expect(trafficLight(bikes: n), TrafficLight.orange, reason: '$n');
      }
    });

    test('AC-08.3 four or more bikes is green', () {
      for (final n in [4, 5, 30]) {
        expect(trafficLight(bikes: n), TrafficLight.green, reason: '$n');
      }
    });

    test('a negative count from a faulty feed is treated as red', () {
      expect(trafficLight(bikes: -1), TrafficLight.red);
    });
  });
}
