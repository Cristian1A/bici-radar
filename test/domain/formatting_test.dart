import 'package:bici_radar/domain/formatting.dart';
import 'package:test/test.dart';

void main() {
  group('displayName (FR-DSP-03, D-032)', () {
    test('AC-06.2 strips the numeric prefix', () {
      expect(displayName('2 - Metro Callao'), 'Metro Callao');
      expect(displayName('112 - Plaza Elíptica'), 'Plaza Elíptica');
    });

    test('keeps names without prefix', () {
      expect(displayName('Plaza Elíptica'), 'Plaza Elíptica');
    });

    test('keeps hyphens inside the name', () {
      expect(displayName('5 - Puerta del Sol - Este'), 'Puerta del Sol - Este');
    });

    test('keeps leading numbers that are part of the name', () {
      expect(displayName('12 de Octubre'), '12 de Octubre');
    });

    test('keeps the raw name if only the prefix exists', () {
      expect(displayName('7 - '), '7 -');
    });
  });

  group('formatDistance (FR-DSP-04)', () {
    test('AC-06.2 rounds to 10 m', () {
      expect(formatDistance(244), '240 m');
      expect(formatDistance(245), '250 m');
      expect(formatDistance(0), '0 m');
      expect(formatDistance(994.9), '990 m');
    });

    test('1,000 m is "1 km"', () {
      expect(formatDistance(1000), '1 km');
      expect(formatDistance(995), '1 km');
    });

    test('beyond 1 km has no defined format (Q-023)', () {
      expect(() => formatDistance(1005), throwsArgumentError);
    });

    test('rejects negative and NaN', () {
      expect(() => formatDistance(-1), throwsArgumentError);
      expect(() => formatDistance(double.nan), throwsArgumentError);
    });
  });

  group('dataAge (FR-DSP-06, D-035)', () {
    final t0 = DateTime.utc(2026, 11, 26, 10);
    DataAge at(Duration elapsed) =>
        dataAge(fetchedAt: t0, now: t0.add(elapsed));

    test('under 1 min is Now', () {
      expect(at(Duration.zero), const AgeNow());
      expect(at(const Duration(seconds: 59)), const AgeNow());
    });

    test('AC-12.1 minutes, rounded down', () {
      expect(at(const Duration(minutes: 1)), const AgeMinutes(1));
      expect(at(const Duration(minutes: 7, seconds: 59)), const AgeMinutes(7));
      expect(
        at(const Duration(minutes: 59, seconds: 59)),
        const AgeMinutes(59),
      );
    });

    test('hours from 60 min, rounded down', () {
      expect(at(const Duration(minutes: 60)), const AgeHours(1));
      expect(at(const Duration(hours: 2, minutes: 59)), const AgeHours(2));
      expect(at(const Duration(days: 2)), const AgeHours(48));
    });

    test('a future fetch time counts as Now', () {
      expect(at(const Duration(minutes: -5)), const AgeNow());
    });
  });
}
