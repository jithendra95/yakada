import '../../core/epoch_day.dart';
import '../../domain/domain.dart';

/// The first day of the week, month, or year that contains [day].
int bucketStartOf(StatsBucket bucket, int day, {required int firstWeekday}) {
  if (bucket == StatsBucket.week) {
    return weekStart(day, firstWeekday: firstWeekday);
  }
  final date = dateFromEpochDay(day);
  return epochDayOf(
    DateTime(date.year, bucket == StatsBucket.month ? date.month : 1),
  );
}

/// The start of the bucket that is [steps] after the one that starts at
/// [start]. [steps] can be negative.
int shiftBucket(StatsBucket bucket, int start, int steps) {
  final date = dateFromEpochDay(start);
  return switch (bucket) {
    StatsBucket.week => start + 7 * steps,
    StatsBucket.month => epochDayOf(DateTime(date.year, date.month + steps)),
    StatsBucket.year => epochDayOf(DateTime(date.year + steps)),
  };
}

/// Every bucket start from the bucket of [fromDay] to the bucket of [toDay].
List<int> bucketStarts(
  StatsBucket bucket, {
  required int fromDay,
  required int toDay,
  required int firstWeekday,
}) {
  final last = bucketStartOf(bucket, toDay, firstWeekday: firstWeekday);
  return [
    for (
      var start = bucketStartOf(bucket, fromDay, firstWeekday: firstWeekday);
      start <= last;
      start = shiftBucket(bucket, start, 1)
    )
      start,
  ];
}
