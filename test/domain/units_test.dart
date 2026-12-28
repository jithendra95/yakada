import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';

void main() {
  group('weight', () {
    test('every 0.5 lb step from 0.5 to 1000 survives a round trip', () {
      for (var v = 0.5; v <= 1000; v += 0.5) {
        final kg = weightFromDisplay(v, WeightUnit.lb);
        final text = formatDecimal(weightToDisplay(kg, WeightUnit.lb));
        expect(parseDecimal(text), v);
      }
    });
    test('kilograms pass through unchanged', () {
      expect(weightToDisplay(62.35, WeightUnit.kg), 62.35);
      expect(weightFromDisplay(62.35, WeightUnit.kg), 62.35);
    });
    test('saving does not round', () {
      expect(weightFromDisplay(135, WeightUnit.lb), 135 * 0.45359237);
    });
  });

  test('distance converts both ways', () {
    expect(distanceToDisplay(5000, DistanceUnit.km), 5);
    expect(distanceFromDisplay(1, DistanceUnit.mi), 1609.344);
    expect(
      distanceToDisplay(
        distanceFromDisplay(3.1, DistanceUnit.mi),
        DistanceUnit.mi,
      ),
      closeTo(3.1, 1e-12),
    );
  });

  test('length converts both ways', () {
    expect(lengthToDisplay(0.38, LengthUnit.cm), closeTo(38, 1e-9));
    expect(lengthToDisplay(0.254, LengthUnit.inch), closeTo(10, 1e-9));
    expect(lengthFromDisplay(10, LengthUnit.inch), closeTo(0.254, 1e-12));
  });

  group('formatDecimal', () {
    test('trims trailing zeros', () {
      expect(formatDecimal(100), '100');
      expect(formatDecimal(2.50), '2.5');
      expect(formatDecimal(1.25), '1.25');
    });
    test('rounds to the requested decimals', () {
      expect(formatDecimal(61.2349), '61.23');
      expect(formatDecimal(61.25, maxDecimals: 0), '61');
    });
    test('uses the decimal separator of the locale', () {
      expect(formatDecimal(2.5, locale: 'de'), '2,5');
    });
    test('adds thousands separators on request only', () {
      expect(formatDecimal(12345), '12345');
      expect(formatDecimal(12345, grouping: true), '12,345');
    });
    test('never returns a negative zero', () {
      expect(formatDecimal(-0.001), '0');
    });
  });

  group('parseDecimal', () {
    test('accepts comma and point', () {
      expect(parseDecimal('2,5'), 2.5);
      expect(parseDecimal(' 2.5 '), 2.5);
      expect(parseDecimal('.5'), 0.5);
      expect(parseDecimal('5.'), 5);
    });
    test('rejects everything else', () {
      for (final s in [
        '',
        '.',
        ',',
        '1.2.3',
        '1,000.5',
        'abc',
        '-5',
        '1e5',
        'NaN',
      ]) {
        expect(parseDecimal(s), isNull, reason: s);
      }
    });
  });

  group('duration', () {
    test('formats minutes and hours', () {
      expect(formatDuration(0), '0:00');
      expect(formatDuration(90), '1:30');
      expect(formatDuration(3599), '59:59');
      expect(formatDuration(3661), '1:01:01');
      expect(formatDuration(-5), '0:00');
    });
    test('parses digits from the right', () {
      expect(parseDurationDigits('130'), 90);
      expect(parseDurationDigits('5'), 5);
      expect(parseDurationDigits('90'), 90);
      expect(parseDurationDigits('10203'), 3723);
      expect(parseDurationDigits('1:30'), 90);
    });
    test('rejects empty and oversized input', () {
      expect(parseDurationDigits(''), isNull);
      expect(parseDurationDigits('1234567'), isNull);
    });
  });

  group('epoch day', () {
    test('round-trips across a year', () {
      final first = epochDayOf(DateTime(2024, 1, 1));
      for (var i = 0; i < 366; i++) {
        expect(epochDayOf(dateFromEpochDay(first + i)), first + i);
      }
      expect(dateFromEpochDay(first + 366), DateTime(2025, 1, 1));
    });
    test('ignores the time of day', () {
      expect(
        epochDayOf(DateTime(2025, 6, 2)),
        epochDayOf(DateTime(2025, 6, 2, 23, 59, 59)),
      );
      expect(epochDayOf(DateTime(1970, 1, 1)), 0);
    });
  });
}
