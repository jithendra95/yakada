import 'dart:math';

import '../models/enums.dart';
import '../models/workout.dart';

/// The weight a set moves. Null when it is unknown or does not apply.
///
/// [weightKg] is the added weight for weighted bodyweight exercises and the
/// assistance for assisted ones.
double? effectiveLoadKg({
  required ExerciseType type,
  required bool usesBodyWeight,
  double? weightKg,
  double? bodyWeightKg,
}) => switch (type) {
  ExerciseType.weightReps ||
  ExerciseType.durationWeight ||
  ExerciseType.weightDistance => weightKg,
  ExerciseType.bodyweightReps => usesBodyWeight ? bodyWeightKg : null,
  ExerciseType.weightedBodyweight =>
    usesBodyWeight && bodyWeightKg != null
        ? bodyWeightKg + (weightKg ?? 0)
        : weightKg,
  ExerciseType.assistedBodyweight =>
    usesBodyWeight && bodyWeightKg != null
        ? max(0, bodyWeightKg - (weightKg ?? 0))
        : null,
  ExerciseType.duration || ExerciseType.distanceDuration => null,
};

/// Load times repetitions. Null for timed and distance types.
double? setVolumeKg({
  required ExerciseType type,
  required bool usesBodyWeight,
  required SetValues values,
  double? bodyWeightKg,
}) {
  final reps = values.reps;
  if (!type.hasReps || reps == null) return null;
  final load = effectiveLoadKg(
    type: type,
    usesBodyWeight: usesBodyWeight,
    weightKg: values.weightKg,
    bodyWeightKg: bodyWeightKg,
  );
  return load == null ? null : load * reps;
}

/// Sums completed sets only.
WorkoutTotals computeTotals(
  List<WorkoutExercise> exercises, {
  double? bodyWeightKg,
}) {
  var workingVolume = 0.0;
  var warmupVolume = 0.0;
  var workingSets = 0;
  var warmupSets = 0;
  for (final item in exercises) {
    for (final set in item.sets) {
      if (!set.isCompleted) continue;
      final volume =
          setVolumeKg(
            type: item.exercise.type,
            usesBodyWeight: item.exercise.usesBodyWeight,
            values: set.values,
            bodyWeightKg: bodyWeightKg,
          ) ??
          0;
      if (set.type == SetType.warmup) {
        warmupVolume += volume;
        warmupSets++;
      } else {
        workingVolume += volume;
        workingSets++;
      }
    }
  }
  return WorkoutTotals(
    workingVolumeKg: workingVolume,
    warmupVolumeKg: warmupVolume,
    workingSets: workingSets,
    warmupSets: warmupSets,
  );
}

bool countsInStats(SetType t, {required bool includeWarmups}) =>
    includeWarmups || t != SetType.warmup;
