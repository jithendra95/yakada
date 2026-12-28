import '../../../domain/domain.dart';

/// Regions for the distribution chart. Twenty muscles are too many to compare.
enum MuscleGroup {
  chest('Chest', {Muscle.chest}),
  back('Back', {Muscle.upperBack, Muscle.lats, Muscle.lowerBack, Muscle.traps}),
  shoulders('Shoulders', {Muscle.shoulders, Muscle.neck}),
  arms('Arms', {Muscle.biceps, Muscle.triceps, Muscle.forearms}),
  core('Core', {Muscle.abdominals}),
  legs('Legs', {
    Muscle.quadriceps,
    Muscle.hamstrings,
    Muscle.glutes,
    Muscle.calves,
    Muscle.abductors,
    Muscle.adductors,
  });

  const MuscleGroup(this.label, this.muscles);

  final String label;
  final Set<Muscle> muscles;
}

/// Sets of cardio, full body, and other exercises belong to no region.
double ungroupedSets(Map<Muscle, double> sets) =>
    (sets[Muscle.cardio] ?? 0) +
    (sets[Muscle.fullBody] ?? 0) +
    (sets[Muscle.other] ?? 0);

/// The share of each region from 0 to 1. The shares add up to 1, or are all 0
/// without any grouped sets.
Map<MuscleGroup, double> groupShares(Map<Muscle, double> sets) {
  final sums = {
    for (final group in MuscleGroup.values)
      group: group.muscles.fold(0.0, (sum, m) => sum + (sets[m] ?? 0)),
  };
  final total = sums.values.fold(0.0, (a, b) => a + b);
  if (total == 0) return sums;
  return sums.map((group, sum) => MapEntry(group, sum / total));
}

/// Most trained first. Ties keep the order of [Muscle].
List<MapEntry<Muscle, double>> rankMuscles(Map<Muscle, double> sets) =>
    sets.entries.where((e) => e.value > 0).toList()..sort(
      (a, b) =>
          a.value == b.value
              ? a.key.index.compareTo(b.key.index)
              : b.value.compareTo(a.value),
    );
