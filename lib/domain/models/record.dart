import 'package:collection/collection.dart';

import 'enums.dart';
import 'workout.dart';

class PersonalRecord {
  const PersonalRecord({
    required this.exerciseId,
    required this.workoutId,
    required this.kind,
    required this.value,
    required this.achievedAt,
    this.setId,
    this.previousValue,
    this.isBaseline = false,
  });

  final String exerciseId;
  final String workoutId;

  /// Null for session records.
  final String? setId;
  final RecordKind kind;

  /// Canonical units: kilograms, repetitions, seconds, or metres.
  final double value;
  final double? previousValue;

  /// True for a first performance. It earns no highlight and no medal.
  final bool isBaseline;
  final DateTime achievedAt;

  @override
  bool operator ==(Object other) =>
      other is PersonalRecord &&
      other.exerciseId == exerciseId &&
      other.workoutId == workoutId &&
      other.setId == setId &&
      other.kind == kind &&
      other.value == value &&
      other.previousValue == previousValue &&
      other.isBaseline == isBaseline &&
      other.achievedAt == achievedAt;

  @override
  int get hashCode => Object.hash(
    exerciseId,
    workoutId,
    setId,
    kind,
    value,
    previousValue,
    isBaseline,
    achievedAt,
  );

  @override
  String toString() =>
      'PersonalRecord(${kind.name}=$value in $workoutId/$setId, '
      'previous: $previousValue, baseline: $isBaseline)';
}

/// All sets of one exercise in one completed workout.
class ExerciseSession {
  const ExerciseSession({
    required this.workoutId,
    required this.title,
    required this.startedAt,
    required this.sets,
    this.bodyWeightKg,
  });

  final String workoutId;
  final String title;
  final DateTime startedAt;
  final double? bodyWeightKg;
  final List<WorkoutSet> sets;

  @override
  bool operator ==(Object other) =>
      other is ExerciseSession &&
      other.workoutId == workoutId &&
      other.title == title &&
      other.startedAt == startedAt &&
      other.bodyWeightKg == bodyWeightKg &&
      const ListEquality<WorkoutSet>().equals(other.sets, sets);

  @override
  int get hashCode => Object.hash(
    workoutId,
    title,
    startedAt,
    bodyWeightKg,
    Object.hashAll(sets),
  );
}
