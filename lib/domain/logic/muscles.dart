import '../models/enums.dart';
import '../models/exercise.dart';

/// Counts 1 per set for the primary muscle and 0.5 for each secondary muscle.
Map<Muscle, double> muscleSetCounts(
  Iterable<({Exercise exercise, int sets})> items,
) {
  final counts = <Muscle, double>{};
  void add(Muscle muscle, double value) =>
      counts.update(muscle, (v) => v + value, ifAbsent: () => value);

  for (final (:exercise, :sets) in items) {
    if (sets <= 0) continue;
    add(exercise.primaryMuscle, sets.toDouble());
    for (final muscle in exercise.secondaryMuscles.toSet()) {
      if (muscle != exercise.primaryMuscle) add(muscle, sets * 0.5);
    }
  }
  return counts;
}
