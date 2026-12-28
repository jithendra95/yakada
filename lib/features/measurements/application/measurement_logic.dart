import 'package:collection/collection.dart';

import 'package:flutter/widgets.dart';

import '../../../core/epoch_day.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Two columns no longer fit from this text size on.
bool usesLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 12.5;

/// One value of one metric.
typedef Reading = ({int day, double value});

/// Keeps the order of [entries].
List<Reading> readingsOf(List<MeasurementEntry> entries, BodyMetric metric) => [
  for (final entry in entries)
    if (entry.values[metric] case final value?) (day: entry.day, value: value),
];

/// Text for an input field, in the user's unit but without it.
String metricToText(BodyMetric metric, double value, Formatters format) =>
    switch (metric) {
      BodyMetric.bodyWeight => format.weight(value, withUnit: false),
      BodyMetric.bodyFat => formatDecimal(value, maxDecimals: 1),
      _ => format.length(value, withUnit: false),
    };

String metricUnit(BodyMetric metric, Formatters format) => switch (metric) {
  BodyMetric.bodyWeight => format.weightUnit.label,
  BodyMetric.bodyFat => '%',
  _ => format.lengthUnit.label,
};

/// Reads typed text into the stored unit. Returns null if the text is not a
/// number or no body can have the value.
double? metricFromText(BodyMetric metric, String text, Formatters format) {
  final typed = parseDecimal(text);
  if (typed == null || typed <= 0) return null;
  final (value, limit) = switch (metric) {
    BodyMetric.bodyWeight => (weightFromDisplay(typed, format.weightUnit), 700),
    BodyMetric.bodyFat => (typed, 100),
    _ => (lengthFromDisplay(typed, format.lengthUnit), 4),
  };
  return value > limit ? null : value;
}

/// "+0.5 kg", "−1 cm", or null if the display shows no change.
String? changeText(
  BodyMetric metric,
  double from,
  double to,
  Formatters format,
) {
  final size = format.bodyMetric(metric, (to - from).abs());
  if (size == format.bodyMetric(metric, 0)) return null;
  return '${to > from ? '+' : '−'}$size';
}

/// Days outside this range can only come from a broken link.
final _firstDay = epochDayOf(DateTime(1900));
final _lastDay = epochDayOf(DateTime(2100));

int safeDay(int? day, {required int today}) =>
    day == null || day < _firstDay || day > _lastDay ? today : day;

/// Removes one value. Deletes the whole entry if nothing else remains.
Future<void> removeReading(
  MeasurementRepository repository,
  int day,
  BodyMetric metric,
) async {
  final entry = await repository.getDay(day);
  if (entry == null) return;
  final rest = {...entry.values}..remove(metric);
  if (rest.isEmpty && entry.note == null && entry.photoPath == null) {
    await repository.delete(day);
  } else {
    await repository.save(entry.copyWith(values: rest));
  }
}

/// Metrics that share a row in the form: left and right sides.
const measurementRows = <(String, List<BodyMetric>)>[
  ('Body weight', [BodyMetric.bodyWeight]),
  ('Body fat', [BodyMetric.bodyFat]),
  ('Neck', [BodyMetric.neck]),
  ('Shoulders', [BodyMetric.shoulders]),
  ('Chest', [BodyMetric.chest]),
  ('Waist', [BodyMetric.waist]),
  ('Abdomen', [BodyMetric.abdomen]),
  ('Hips', [BodyMetric.hips]),
  ('Biceps', [BodyMetric.leftBiceps, BodyMetric.rightBiceps]),
  ('Forearms', [BodyMetric.leftForearm, BodyMetric.rightForearm]),
  ('Thighs', [BodyMetric.leftThigh, BodyMetric.rightThigh]),
  ('Calves', [BodyMetric.leftCalf, BodyMetric.rightCalf]),
];

/// The newest reading before [day], per metric. [entries] are newest first.
Map<BodyMetric, double> valuesBefore(List<MeasurementEntry> entries, int day) =>
    {
      for (final metric in BodyMetric.values)
        if (entries.firstWhereOrNull(
              (e) => e.day < day && e.values.containsKey(metric),
            )
            case final entry?)
          metric: entry.values[metric]!,
    };
