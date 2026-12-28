import '../../../domain/domain.dart';

const _setupSeconds = 45;
const _secondsPerRep = 3;

/// A rough session length: set-up, work, and rest.
///
/// Like the live timer, it counts no rest before a drop set, and one rest per
/// superset round.
int estimateRoutineSeconds(
  List<RoutineExercise> exercises, {
  required int defaultRest,
}) {
  var total = 0;
  for (final (i, e) in exercises.indexed) {
    final rest = resolveRest(
      workoutExercise: e.restSeconds,
      exercise: e.exercise.restSeconds,
      fallback: defaultRest,
    );
    final leadsInSuperset =
        e.supersetGroup != null &&
        exercises.skip(i + 1).any((o) => o.supersetGroup == e.supersetGroup);
    total += _setupSeconds;
    for (final (j, set) in e.sets.indexed) {
      total += _workSeconds(e.exercise.type, set.targets);
      final next = e.sets.elementAtOrNull(j + 1);
      if (!leadsInSuperset && next?.type != SetType.drop) total += rest;
    }
  }
  return total;
}

int _workSeconds(ExerciseType type, SetTargets targets) {
  if (targets.durationS case final seconds?) return seconds;
  if (type.hasReps) {
    return (targets.repsMax ?? targets.repsMin ?? 10) * _secondsPerRep;
  }
  return 60;
}
