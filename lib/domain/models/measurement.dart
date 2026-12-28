import 'package:collection/collection.dart';

import 'enums.dart';

/// All measurements of one local day, in kilograms, percent, or metres.
class MeasurementEntry {
  const MeasurementEntry({
    required this.day,
    this.values = const {},
    this.note,
    this.photoPath,
  });

  final int day;
  final Map<BodyMetric, double> values;
  final String? note;
  final String? photoPath;

  MeasurementEntry copyWith({
    int? day,
    Map<BodyMetric, double>? values,
    String? Function()? note,
    String? Function()? photoPath,
  }) => MeasurementEntry(
    day: day ?? this.day,
    values: values ?? this.values,
    note: note != null ? note() : this.note,
    photoPath: photoPath != null ? photoPath() : this.photoPath,
  );

  static const _values = MapEquality<BodyMetric, double>();

  @override
  bool operator ==(Object other) =>
      other is MeasurementEntry &&
      other.day == day &&
      other.note == note &&
      other.photoPath == photoPath &&
      _values.equals(other.values, values);

  @override
  int get hashCode => Object.hash(day, note, photoPath, _values.hash(values));
}
