import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';

void main() {
  int day(int y, int m, int d) => epochDayOf(DateTime(y, m, d));

  test('weekStart respects the first weekday', () {
    final wednesday = day(2025, 6, 4);
    expect(
      weekStart(wednesday, firstWeekday: DateTime.monday),
      day(2025, 6, 2),
    );
    expect(
      weekStart(wednesday, firstWeekday: DateTime.sunday),
      day(2025, 6, 1),
    );
    expect(
      weekStart(wednesday, firstWeekday: DateTime.saturday),
      day(2025, 5, 31),
    );
  });
  test('weekStart of the first weekday is the day itself', () {
    expect(weekStart(day(2025, 6, 2), firstWeekday: 1), day(2025, 6, 2));
    expect(weekStart(day(2025, 6, 1), firstWeekday: 7), day(2025, 6, 1));
  });
  test('weekStart works before 1970', () {
    expect(weekStart(day(1969, 12, 31), firstWeekday: 1), day(1969, 12, 29));
  });

  ({int current, int longest}) streak(
    List<int> days,
    int today, {
    int first = DateTime.monday,
  }) => weeklyStreak(days, today: today, firstWeekday: first);

  test('no training gives no streak', () {
    expect(streak([], day(2025, 6, 2)), (current: 0, longest: 0));
  });
  test('continues across the end of the year', () {
    expect(
      streak([
        day(2024, 12, 18),
        day(2024, 12, 27),
        day(2025, 1, 1),
        day(2025, 1, 8),
      ], day(2025, 1, 9)),
      (current: 4, longest: 4),
    );
  });
  test('an untrained current week does not break the streak', () {
    final days = [day(2025, 5, 21), day(2025, 5, 28)];
    expect(streak(days, day(2025, 6, 4)), (current: 2, longest: 2));
    expect(streak(days, day(2025, 6, 9)), (current: 0, longest: 2));
  });
  test('several days in one week count once', () {
    expect(
      streak([
        day(2025, 6, 2),
        day(2025, 6, 3),
        day(2025, 6, 8),
      ], day(2025, 6, 8)),
      (current: 1, longest: 1),
    );
  });
  test('the first weekday decides if two days share a week', () {
    final days = [day(2025, 6, 1), day(2025, 6, 2)];
    expect(streak(days, day(2025, 6, 2)).current, 2);
    expect(streak(days, day(2025, 6, 2), first: DateTime.sunday).current, 1);
  });
  test('reports a longer streak from the past', () {
    expect(
      streak([
        day(2025, 3, 3),
        day(2025, 3, 10),
        day(2025, 3, 17),
        day(2025, 6, 2),
      ], day(2025, 6, 2)),
      (current: 1, longest: 3),
    );
  });
  test('ignores future days', () {
    expect(streak([day(2025, 7, 1)], day(2025, 6, 2)), (
      current: 0,
      longest: 0,
    ));
  });
}
