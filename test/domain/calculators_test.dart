import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';

void main() {
  group('plates', () {
    final kg = PlateSet.kgDefaults.plates;
    final lb = PlateSet.lbDefaults.plates;

    test('loads the heaviest plates first', () {
      final r = calculatePlates(target: 142.5, bar: 20, plates: kg);
      expect(r.perSide, [25, 25, 10, 1.25]);
      expect(r.achieved, 142.5);
      expect(r.isExact, isTrue);
    });
    test('an unreachable target gives the lower load and the difference', () {
      final r = calculatePlates(target: 101, bar: 20, plates: kg);
      expect(r.achieved, 100);
      expect(r.difference, 1);
    });
    test('a target equal to the bar needs no plates', () {
      final r = calculatePlates(target: 20, bar: 20, plates: kg);
      expect(r.perSide, isEmpty);
      expect(r.isExact, isTrue);
    });
    test('a target below the bar gives a negative difference', () {
      final r = calculatePlates(target: 15, bar: 20, plates: kg);
      expect(r.perSide, isEmpty);
      expect(r.achieved, 20);
      expect(r.difference, -5);
    });
    test('handles pound decimals exactly', () {
      final r = calculatePlates(target: 140, bar: 45, plates: lb);
      expect(r.perSide, [45, 2.5]);
      expect(
        calculatePlates(target: 45.5, bar: 45, plates: [0.25]).isExact,
        isTrue,
      );
    });
    test('ignores plate order, duplicates, and zero', () {
      final r = calculatePlates(target: 60, bar: 20, plates: [10, 0, 20, 20]);
      expect(r.perSide, [20]);
    });
    test('works without plates', () {
      final r = calculatePlates(target: 60, bar: 20, plates: []);
      expect(r.achieved, 20);
      expect(r.difference, 40);
    });
  });

  group('warm-up', () {
    test('rounds each step', () {
      expect(
        buildWarmup(
          working: 102.5,
          scheme: defaultWarmupScheme,
          roundingStep: 2.5,
          minimum: 20,
        ),
        [
          (weight: 40.0, reps: 5),
          (weight: 62.5, reps: 5),
          (weight: 82.5, reps: 3),
        ],
      );
    });
    test('never goes below the bar', () {
      final sets = buildWarmup(
        working: 30,
        scheme: defaultWarmupScheme,
        roundingStep: 2.5,
        minimum: 20,
      );
      expect(sets.map((s) => s.weight), [20, 20, 25]);
    });
    test('keeps exact values without a rounding step', () {
      final sets = buildWarmup(
        working: 33,
        scheme: const [WarmupStep(percent: 50, reps: 8)],
        roundingStep: 0,
      );
      expect(sets.single, (weight: 16.5, reps: 8));
    });
    test('an empty scheme gives no sets', () {
      expect(buildWarmup(working: 100, scheme: [], roundingStep: 2.5), isEmpty);
    });
  });

  group('muscles', () {
    test('counts 1 for primary and 0.5 for secondary', () {
      final counts = muscleSetCounts([
        (exercise: bench, sets: 3),
        (exercise: pushUp, sets: 2),
      ]);
      expect(counts, {
        Muscle.chest: 5,
        Muscle.shoulders: 1.5,
        Muscle.triceps: 1.5,
      });
    });
    test('ignores exercises without sets and repeated muscles', () {
      final odd = bench.copyWith(
        secondaryMuscles: [Muscle.chest, Muscle.triceps, Muscle.triceps],
      );
      expect(
        muscleSetCounts([(exercise: odd, sets: 2), (exercise: squat, sets: 0)]),
        {Muscle.chest: 2, Muscle.triceps: 1},
      );
    });
  });
}
