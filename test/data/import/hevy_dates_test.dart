import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/import/hevy_dates.dart';

void main() {
  final evening = DateTime(2025, 3, 28, 17, 29);

  for (final text in [
    '28 Mar 2025, 17:29',
    '28 Mar 2025, 17:29:00',
    '28 March 2025 17:29',
    '28 Mar 2025, 5:29 PM',
    '28 Mar 2025, 5:29\u202Fpm',
    '28 Mar 2025, 5:29 p.m.',
    'Mar 28, 2025, 5:29 PM',
    'Mar 28, 2025 at 5:29 PM',
    '28. März 2025, 17:29',
    '28 mars 2025, 17:29',
    '28 de mar. de 2025, 17:29',
    '28-Mar-2025 17:29',
    '2025-03-28 17:29:00',
    '2025-03-28T17:29',
    '2025-03-28T17:29:00.000',
    '2025/03/28 17:29',
    '28/03/2025, 17:29',
    '03/28/2025, 5:29 PM',
    '28.03.2025 17.29',
  ]) {
    test('reads "$text"', () => expect(parseHevyDate(text), evening));
  }

  test('reads noon, midnight, and seconds', () {
    expect(parseHevyDate('1 Jan 2025, 12:05 AM'), DateTime(2025, 1, 1, 0, 5));
    expect(parseHevyDate('1 Jan 2025, 12:05 PM'), DateTime(2025, 1, 1, 12, 5));
    expect(
      parseHevyDate('1 Jan 2025, 09:05:07'),
      DateTime(2025, 1, 1, 9, 5, 7),
    );
  });

  test('converts a time zone to local time', () {
    expect(
      parseHevyDate('2025-03-28T17:29:00Z'),
      DateTime.utc(2025, 3, 28, 17, 29).toLocal(),
    );
    expect(
      parseHevyDate('2025-03-28 17:29:00 +0200'),
      DateTime.utc(2025, 3, 28, 15, 29).toLocal(),
    );
  });

  for (final text in [
    '',
    'yesterday',
    '28 Mar 2025',
    '31 Feb 2025, 10:00',
    '28 Mar 2025, 25:00',
    '28 Mar 2025, 13:00 PM',
    '28 Mar 25, 17:29',
    '3 jui 2025, 10:00',
    '3 marras 2025, 10:00',
    '2025-02-31T10:00:00Z',
  ]) {
    test('rejects "$text"', () => expect(parseHevyDate(text), isNull));
  }

  test('tells short French June and July apart', () {
    expect(parseHevyDate('3 juin 2025, 10:00'), DateTime(2025, 6, 3, 10));
    expect(parseHevyDate('3 juil. 2025, 10:00'), DateTime(2025, 7, 3, 10));
    expect(parseHevyDate('3 août 2025, 10:00'), DateTime(2025, 8, 3, 10));
  });

  group('numeric dates', () {
    const open = '03/04/2025 10:00';

    test('need evidence for the order', () {
      expect(isAmbiguousDate(open), isTrue);
      expect(parseHevyDate(open), isNull);
      expect(
        parseHevyDate(open, order: NumericDateOrder.dayFirst),
        DateTime(2025, 4, 3, 10),
      );
      expect(
        parseHevyDate(open, order: NumericDateOrder.monthFirst),
        DateTime(2025, 3, 4, 10),
      );
    });

    test('take the order from the other dates', () {
      expect(
        numericDateOrder([open, '28/03/2025 10:00']),
        NumericDateOrder.dayFirst,
      );
      expect(
        numericDateOrder([open, '03/28/2025 10:00']),
        NumericDateOrder.monthFirst,
      );
      expect(numericDateOrder([open]), isNull);
      expect(
        numericDateOrder(['28/03/2025 10:00', '03/28/2025 10:00']),
        isNull,
      );
    });

    test('are clear if day and month are equal', () {
      expect(parseHevyDate('03/03/2025 10:00'), DateTime(2025, 3, 3, 10));
      expect(isAmbiguousDate('03/03/2025 10:00'), isFalse);
    });
  });
}
