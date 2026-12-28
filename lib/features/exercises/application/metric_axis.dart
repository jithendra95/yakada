import '../../../domain/domain.dart';
import '../../../shared/format/formatters.dart';
import '../../../shared/format/labels.dart';

/// Converts a series to display units before it reaches a chart, so axis steps
/// are round numbers in pounds and miles too.
class MetricAxis {
  const MetricAxis._(this.convert, this.format, this.formatFull);

  factory MetricAxis.of(
    ExerciseMetric metric,
    Formatters f,
    Iterable<double> values,
  ) {
    MetricAxis numeric(
      double Function(double) convert,
      String unit, {
      int decimals = 2,
    }) {
      String text(double v) =>
          formatDecimal(v, maxDecimals: decimals, grouping: true);
      return MetricAxis._(convert, text, (v) => '${text(v)} $unit');
    }

    String time(double v) => formatDuration(v.round());

    switch (metric) {
      case ExerciseMetric.heaviestWeight || ExerciseMetric.bestE1rm:
        return numeric(
          (v) => weightToDisplay(v, f.weightUnit),
          f.weightUnit.label,
        );
      case ExerciseMetric.bestSetVolume || ExerciseMetric.sessionVolume:
        return numeric(
          (v) => weightToDisplay(v, f.weightUnit),
          f.weightUnit.label,
          decimals: 0,
        );
      case ExerciseMetric.mostReps || ExerciseMetric.totalReps:
        return numeric((v) => v, 'reps', decimals: 1);
      case ExerciseMetric.longestDistance || ExerciseMetric.totalDistance:
        final short = values.every((v) => v < 1000);
        return numeric(
          (v) =>
              short
                  ? shortDistanceToDisplay(v, f.distanceUnit)
                  : distanceToDisplay(v, f.distanceUnit),
          f.distanceLabel(short: short),
        );
      case ExerciseMetric.longestDuration || ExerciseMetric.totalDuration:
        return MetricAxis._((v) => v, time, time);
      case ExerciseMetric.bestPace:
        final perUnit =
            f.distanceUnit == DistanceUnit.km ? 1.0 : metresPerMile / 1000;
        return MetricAxis._(
          (v) => v * perUnit,
          time,
          (v) => '${time(v)} /${f.distanceUnit.label}',
        );
    }
  }

  /// Canonical value to display value.
  final double Function(double value) convert;

  /// Both take display values. [format] leaves out the unit.
  final String Function(double value) format;
  final String Function(double value) formatFull;

  List<ChartPoint> points(List<ChartPoint> canonical) => [
    for (final p in canonical)
      ChartPoint(date: p.date, value: convert(p.value), workoutId: p.workoutId),
  ];
}
