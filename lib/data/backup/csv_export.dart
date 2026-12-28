import 'package:intl/intl.dart';

import '../../domain/domain.dart';

/// Spreadsheets run text that starts with one of these characters as a formula.
final _formulaStart = RegExp(r'^\s*[=+\-@]|^[\t\r\n]');

/// Makes text that a user typed safe for spreadsheets.
String? csvText(String? text) {
  if (text == null || text.isEmpty) return null;
  return _formulaStart.hasMatch(text) ? "'$text" : text;
}

/// A plain number with a decimal point, in any language.
String? csvNumber(double? value) =>
    value == null ? null : formatDecimal(value, maxDecimals: 3);

String csvDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
String csvTime(DateTime d) => DateFormat('HH:mm').format(d);

/// Writes RFC 4180 rows. Quotes separators, quotes, and line breaks.
String toCsv(List<List<Object?>> rows) =>
    rows.map((row) => row.map(_cell).join(',')).join('\r\n');

final _needsQuotes = RegExp('[",\r\n]');

String _cell(Object? value) {
  final text = value?.toString() ?? '';
  return _needsQuotes.hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
}
