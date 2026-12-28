import 'package:intl/intl.dart';

import '../models/enums.dart';

const double kgPerLb = 0.45359237;
const double metresPerMile = 1609.344;
const double metresPerInch = 0.0254;
const double metresPerYard = 0.9144;

double weightToDisplay(double kg, WeightUnit u) =>
    u == WeightUnit.kg ? kg : kg / kgPerLb;

double weightFromDisplay(double v, WeightUnit u) =>
    u == WeightUnit.kg ? v : v * kgPerLb;

double distanceToDisplay(double m, DistanceUnit u) =>
    m / (u == DistanceUnit.km ? 1000 : metresPerMile);

double distanceFromDisplay(double v, DistanceUnit u) =>
    v * (u == DistanceUnit.km ? 1000 : metresPerMile);

/// Short distances, such as sled pushes, show in metres or yards.
double shortDistanceToDisplay(double m, DistanceUnit u) =>
    u == DistanceUnit.km ? m : m / metresPerYard;

double shortDistanceFromDisplay(double v, DistanceUnit u) =>
    u == DistanceUnit.km ? v : v * metresPerYard;

double lengthToDisplay(double m, LengthUnit u) =>
    u == LengthUnit.cm ? m * 100 : m / metresPerInch;

double lengthFromDisplay(double v, LengthUnit u) =>
    u == LengthUnit.cm ? v / 100 : v * metresPerInch;

final Map<(String, int, bool), NumberFormat> _formats = {};

/// Rounds to [maxDecimals] and trims trailing zeros.
///
/// Output has no thousands separators unless [grouping] is set, so
/// [parseDecimal] can read it back.
String formatDecimal(
  double v, {
  int maxDecimals = 2,
  String locale = 'en',
  bool grouping = false,
}) {
  final format = _formats.putIfAbsent(
    (locale, maxDecimals, grouping),
    () =>
        NumberFormat(grouping ? '#,##0' : '0', locale)
          ..minimumFractionDigits = 0
          ..maximumFractionDigits = maxDecimals,
  );
  final text = format.format(v);
  return text == '-0' ? '0' : text;
}

final RegExp _decimal = RegExp(r'^(\d+\.?\d*|\.\d+)$');

/// Reads an unsigned decimal with ',' or '.' as separator. Returns null for
/// anything else.
double? parseDecimal(String s) {
  final text = s.trim().replaceAll(',', '.');
  return _decimal.hasMatch(text) ? double.parse(text) : null;
}

/// Formats as `m:ss`, or `h:mm:ss` from one hour.
String formatDuration(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final h = total ~/ 3600;
  final m = total % 3600 ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// Reads digits from the right as `hmmss`. "130" is 1:30, so 90 seconds.
/// Separators are ignored. Returns null for no digits or more than six.
int? parseDurationDigits(String digits) {
  final clean = digits.replaceAll(RegExp(r'\D'), '');
  if (clean.isEmpty || clean.length > 6) return null;
  final padded = clean.padLeft(6, '0');
  return int.parse(padded.substring(0, 2)) * 3600 +
      int.parse(padded.substring(2, 4)) * 60 +
      int.parse(padded.substring(4));
}
