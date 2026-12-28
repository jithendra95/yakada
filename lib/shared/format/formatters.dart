import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../domain/domain.dart';
import 'labels.dart';

/// Rebuilds its listeners when a unit setting changes.
final formattersProvider = Provider<Formatters>((ref) {
  final (weight, distance, length) = ref.watch(
    settingsProvider.select(
      (s) => (s.weightUnit, s.distanceUnit, s.lengthUnit),
    ),
  );
  return Formatters(
    weightUnit: weight,
    distanceUnit: distance,
    lengthUnit: length,
  );
});

/// Turns canonical values into display text in the user's units.
class Formatters {
  const Formatters({
    this.weightUnit = WeightUnit.kg,
    this.distanceUnit = DistanceUnit.km,
    this.lengthUnit = LengthUnit.cm,
    this.locale = 'en',
  });

  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;
  final LengthUnit lengthUnit;
  final String locale;

  /// "62.5 kg"
  String weight(double kg, {bool withUnit = true}) => _join(
    formatDecimal(weightToDisplay(kg, weightUnit), locale: locale),
    withUnit ? weightUnit.label : null,
  );

  /// "12,340 kg"
  String volume(double kg, {bool withUnit = true}) => _join(
    formatDecimal(
      weightToDisplay(kg, weightUnit),
      maxDecimals: 0,
      locale: locale,
      grouping: true,
    ),
    withUnit ? weightUnit.label : null,
  );

  /// "5.2 km", or "20 m" with [short].
  String distance(double m, {bool withUnit = true, bool short = false}) =>
      _join(
        formatDecimal(
          short
              ? shortDistanceToDisplay(m, distanceUnit)
              : distanceToDisplay(m, distanceUnit),
          locale: locale,
        ),
        withUnit ? distanceLabel(short: short) : null,
      );

  String distanceLabel({bool short = false}) =>
      short ? distanceUnit.shortLabel : distanceUnit.label;

  /// "38.5 cm"
  String length(double m, {bool withUnit = true}) => _join(
    formatDecimal(
      lengthToDisplay(m, lengthUnit),
      maxDecimals: 1,
      locale: locale,
    ),
    withUnit ? lengthUnit.label : null,
  );

  /// "1:30" or "1:02:03"
  String duration(int seconds) => formatDuration(seconds);

  /// "1 h 5 min", for totals and workout lengths.
  String durationLong(int seconds) {
    final minutes = (seconds / 60).round();
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// "5:12 /km" from seconds per kilometre.
  String pace(double secondsPerKm) {
    final perUnit =
        distanceUnit == DistanceUnit.km
            ? secondsPerKm
            : secondsPerKm * metresPerMile / 1000;
    return '${formatDuration(perUnit.round())} /${distanceUnit.label}';
  }

  // Dates pass no locale: any explicit locale, even 'en', needs
  // `initializeDateFormatting` first.

  /// "2 Jun 2025"
  String date(DateTime d) => DateFormat('d MMM y').format(d);

  /// "Mon, 2 Jun"
  String dateShort(DateTime d) => DateFormat('EEE, d MMM').format(d);

  /// "June 2025"
  String month(DateTime d) => DateFormat('MMMM y').format(d);

  /// "18:05"
  String time(DateTime d) => DateFormat.Hm().format(d);

  String dateTime(DateTime d) => '${date(d)}, ${time(d)}';

  /// One set as text, such as "100 kg × 5". Missing values show as "–".
  String setLine(ExerciseType type, SetValues v) {
    final kg = v.weightKg == null ? '–' : weight(v.weightKg!);
    final reps = v.reps?.toString() ?? '–';
    final time = v.durationS == null ? '–' : duration(v.durationS!);
    String far({bool short = false}) =>
        v.distanceM == null ? '–' : distance(v.distanceM!, short: short);
    return switch (type) {
      ExerciseType.weightReps => '$kg × $reps',
      ExerciseType.bodyweightReps => '$reps reps',
      ExerciseType.weightedBodyweight => '+$kg × $reps',
      ExerciseType.assistedBodyweight => '−$kg × $reps',
      ExerciseType.duration => time,
      ExerciseType.durationWeight => '$kg × $time',
      ExerciseType.distanceDuration => '${far()} in $time',
      ExerciseType.weightDistance => '$kg × ${far(short: true)}',
    };
  }

  /// "8 reps", "8–12 reps", or null without a target.
  String? repTarget(SetTargets t) {
    final min = t.repsMin ?? t.repsMax;
    if (min == null) return null;
    return t.hasRepRange ? '${t.repsMin}–${t.repsMax} reps' : '$min reps';
  }

  String record(RecordKind kind, double value) => switch (kind) {
    RecordKind.heaviestWeight || RecordKind.bestE1rm => weight(value),
    RecordKind.bestSetVolume || RecordKind.bestSessionVolume => volume(value),
    RecordKind.mostReps ||
    RecordKind.mostSessionReps => '${value.round()} reps',
    RecordKind.longestDuration => duration(value.round()),
    RecordKind.longestDistance => _autoDistance(value),
  };

  String exerciseMetric(
    ExerciseMetric metric,
    double value,
  ) => switch (metric) {
    ExerciseMetric.heaviestWeight || ExerciseMetric.bestE1rm => weight(value),
    ExerciseMetric.bestSetVolume ||
    ExerciseMetric.sessionVolume => volume(value),
    ExerciseMetric.mostReps ||
    ExerciseMetric.totalReps => '${value.round()} reps',
    ExerciseMetric.longestDuration ||
    ExerciseMetric.totalDuration => duration(value.round()),
    ExerciseMetric.longestDistance ||
    ExerciseMetric.totalDistance => _autoDistance(value),
    ExerciseMetric.bestPace => pace(value),
  };

  String bodyMetric(BodyMetric metric, double value) => switch (metric) {
    BodyMetric.bodyWeight => weight(value),
    BodyMetric.bodyFat =>
      '${formatDecimal(value, maxDecimals: 1, locale: locale)}%',
    _ => length(value),
  };

  /// Uses metres or yards below 1,000 m.
  String _autoDistance(double m) => distance(m, short: m < 1000);

  String _join(String value, String? unit) =>
      unit == null ? value : '$value $unit';

  @override
  bool operator ==(Object other) =>
      other is Formatters &&
      other.weightUnit == weightUnit &&
      other.distanceUnit == distanceUnit &&
      other.lengthUnit == lengthUnit &&
      other.locale == locale;

  @override
  int get hashCode => Object.hash(weightUnit, distanceUnit, lengthUnit, locale);
}
