/// Days since 1970-01-01 for the local calendar date of [dateTime].
///
/// The value uses the date fields only, so daylight saving changes never shift it.
int epochDayOf(DateTime dateTime) {
  final local = dateTime.toLocal();
  return DateTime.utc(
        local.year,
        local.month,
        local.day,
      ).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

/// Local midnight of [epochDay].
DateTime dateFromEpochDay(int epochDay) {
  final utc = DateTime.utc(1970, 1, 1 + epochDay);
  return DateTime(utc.year, utc.month, utc.day);
}
