/// The order of day and month in dates such as 03/04/2025.
enum NumericDateOrder { dayFirst, monthFirst }

/// Finds the order from dates that allow only one, such as 28/03/2025. Null
/// means that no date decides, or that dates contradict each other.
NumericDateOrder? numericDateOrder(Iterable<String> dates) {
  final orders = <NumericDateOrder>{};
  for (final text in dates) {
    final match = _numeric.firstMatch(_clean(text));
    if (match == null) continue;
    if (int.parse(match[1]!) > 12) orders.add(NumericDateOrder.dayFirst);
    if (int.parse(match[3]!) > 12) orders.add(NumericDateOrder.monthFirst);
  }
  return orders.length == 1 ? orders.single : null;
}

/// True for a numeric date that needs a [NumericDateOrder].
bool isAmbiguousDate(String text) {
  final match = _numeric.firstMatch(_clean(text));
  return match != null &&
      match[2] != '.' &&
      int.parse(match[1]!) <= 12 &&
      int.parse(match[3]!) <= 12 &&
      match[1] != match[3];
}

/// Reads a date with a time as local time. Returns null for anything unclear.
///
/// Accepts "28 Mar 2025, 17:29", "Mar 28, 2025, 5:29 PM", ISO 8601, and
/// numeric dates. A numeric date with an open day and month needs [order].
DateTime? parseHevyDate(String text, {NumericDateOrder? order}) {
  final clean = _clean(text);
  final iso = _iso.firstMatch(clean);
  if (iso != null) {
    final zone = iso[7];
    if (zone != null) {
      if (_checked(iso[1], iso[2], iso[3], iso[4], iso[5], iso[6]) == null) {
        return null;
      }
      return DateTime.tryParse(
        '${iso[1]}-${iso[2]}-${iso[3]}T${iso[4]}:${iso[5]}:${iso[6] ?? '00'}'
        '${zone.toUpperCase()}',
      )?.toLocal();
    }
    return _checked(iso[1], iso[2], iso[3], iso[4], iso[5], iso[6]);
  }

  final time = _time.firstMatch(clean);
  if (time == null) return null;
  var hour = int.parse(time[1]!);
  final half = time[4]?.toLowerCase();
  if (half != null) {
    if (hour < 1 || hour > 12) return null;
    hour = hour % 12 + (half == 'p' ? 12 : 0);
  }
  final date = clean.substring(0, time.start).trim();
  DateTime? at(String? year, Object? month, String? day) =>
      _checked(year, '$month', day, '$hour', time[2], time[3]);

  final yearFirst = _yearFirst.firstMatch(date);
  if (yearFirst != null) return at(yearFirst[1], yearFirst[2], yearFirst[3]);

  final numeric = _numeric.firstMatch(clean);
  if (numeric != null) {
    final a = int.parse(numeric[1]!);
    final b = int.parse(numeric[3]!);
    final resolved =
        // Countries that write dots put the day first.
        a > 12 || a == b || (numeric[2] == '.' && b <= 12)
            ? NumericDateOrder.dayFirst
            : b > 12
            ? NumericDateOrder.monthFirst
            : order;
    return switch (resolved) {
      NumericDateOrder.dayFirst => at(numeric[4], b, numeric[1]),
      NumericDateOrder.monthFirst => at(numeric[4], a, numeric[3]),
      null => null,
    };
  }

  final dayName = _dayThenMonth.firstMatch(date);
  if (dayName != null) {
    final month = _monthOf(dayName[2]!);
    return month == null ? null : at(dayName[3], month, dayName[1]);
  }
  final nameDay = _monthThenDay.firstMatch(date);
  if (nameDay != null) {
    final month = _monthOf(nameDay[1]!);
    return month == null ? null : at(nameDay[3], month, nameDay[2]);
  }
  return null;
}

/// Commas and all kinds of spaces become one space.
String _clean(String text) => text.replaceAll(RegExp(r'[\s,]+'), ' ').trim();

final _iso = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?'
  r' ?(Z|[+-]\d{2}:?\d{2})?$',
  caseSensitive: false,
);
final _time = RegExp(
  r' (\d{1,2})[:.](\d{2})(?:[:.](\d{2}))?(?: ?([ap])\.? ?m\.?)?$',
  caseSensitive: false,
);
final _yearFirst = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$');
final _numeric = RegExp(r'^(\d{1,2})([/.-])(\d{1,2})\2(\d{4})(?= )');
final _dayThenMonth = RegExp(
  r'^(\d{1,2})\.?[ -](?:de )?(\p{L}{3,})\.?[ -](?:de )?(\d{4})(?: at)?$',
  unicode: true,
  caseSensitive: false,
);
final _monthThenDay = RegExp(
  r'^(\p{L}{3,})\.? (\d{1,2})(?:st|nd|rd|th)? (\d{4})(?: at)?$',
  unicode: true,
  caseSensitive: false,
);

/// Null for impossible values, such as 31 February or 25:00.
DateTime? _checked(
  String? year,
  String? month,
  String? day,
  String? hour,
  String? minute,
  String? second,
) {
  final [y, m, d, h, min, s] = [
    for (final part in [year, month, day, hour, minute, second ?? '0'])
      int.parse(part!),
  ];
  final date = DateTime.utc(y, m, d);
  if (date.month != m || date.day != d) return null;
  if (h > 23 || min > 59 || s > 59) return null;
  return DateTime(y, m, d, h, min, s);
}

/// Month names in the languages with Latin script that share few letters.
/// The device language must not matter, because the file can come from another
/// phone. Accents are folded.
const _months = [
  'january januar janvier januari janeiro enero gennaio',
  'february februar fevrier februari fevereiro febrero febbraio',
  'march marz mars marzo marco maart mrt',
  'april avril abril aprile',
  'may mai mei maio mayo maggio maj',
  'june juni juin junho junio giugno',
  'july juli juillet julho julio luglio',
  'august aout augustus augusti agosto',
  'september septembre setembro septiembre setiembre settembre sept',
  'october oktober octobre outubro octubre ottobre',
  'november novembre novembro noviembre',
  'december dezember decembre dezembro diciembre dicembre',
];

/// Null if the word fits no month or more than one, such as "jui".
int? _monthOf(String word) {
  final text = word
      .toLowerCase()
      .replaceAll(RegExp('[éèê]'), 'e')
      .replaceAll('ä', 'a')
      .replaceAll(RegExp('[ûü]'), 'u')
      .replaceAll('ç', 'c');
  final found = [
    for (final (i, names) in _months.indexed)
      if (names.split(' ').any((name) => name.startsWith(text))) i + 1,
  ];
  return found.length == 1 ? found.single : null;
}
