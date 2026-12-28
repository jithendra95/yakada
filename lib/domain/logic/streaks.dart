import 'dart:math';

/// The first day of the week that contains [epochDay]. [firstWeekday] runs from
/// 1 (Monday) to 7 (Sunday).
int weekStart(int epochDay, {required int firstWeekday}) {
  // Epoch day 0 was a Thursday, weekday 4. Dart's % is never negative here.
  final weekday = (epochDay + 3) % 7 + 1;
  return epochDay - (weekday - firstWeekday) % 7;
}

/// Counts consecutive weeks with at least one trained day.
///
/// A current week without training does not break the streak until it ends.
({int current, int longest}) weeklyStreak(
  Iterable<int> days, {
  required int today,
  required int firstWeekday,
}) {
  final weeks = {
    for (final day in days)
      if (day <= today) weekStart(day, firstWeekday: firstWeekday),
  };
  final sorted = weeks.toList()..sort();

  var longest = 0;
  var run = 0;
  int? previous;
  for (final week in sorted) {
    run = previous != null && week - previous == 7 ? run + 1 : 1;
    longest = max(longest, run);
    previous = week;
  }

  var cursor = weekStart(today, firstWeekday: firstWeekday);
  if (!weeks.contains(cursor)) cursor -= 7;
  var current = 0;
  while (weeks.contains(cursor)) {
    current++;
    cursor -= 7;
  }
  return (current: current, longest: longest);
}
