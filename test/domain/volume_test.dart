import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';

void main() {
  double? volume(Exercise e, SetValues v, [double? bodyWeight]) => setVolumeKg(
    type: e.type,
    usesBodyWeight: e.usesBodyWeight,
    values: v,
    bodyWeightKg: bodyWeight,
  );

  const set = SetValues(weightKg: 20, reps: 10, durationS: 60, distanceM: 100);
  // (exercise, without body weight, with 80 kg body weight)
  const cases = [
    (bench, 200.0, 200.0),
    (pushUp, null, null),
    (pullUp, null, 800.0),
    (weightedPullUp, 200.0, 1000.0),
    (assistedDip, null, 600.0),
    (plank, null, null),
    (weightedPlank, null, null),
    (running, null, null),
    (sledPush, null, null),
  ];
  for (final (exercise, without, with80) in cases) {
    test('volume of ${exercise.name}', () {
      expect(volume(exercise, set), without);
      expect(volume(exercise, set, 80), with80);
    });
  }

  test('a custom weighted bodyweight exercise counts added weight only', () {
    final custom = weightedPullUp.copyWith(usesBodyWeight: false);
    expect(volume(custom, set, 80), 200);
  });

  test('assistance above body weight gives zero load, not a negative one', () {
    expect(volume(assistedDip, const SetValues(weightKg: 100, reps: 5), 80), 0);
  });

  test('missing reps give no volume', () {
    expect(volume(bench, const SetValues(weightKg: 100)), isNull);
  });

  test('timed exercises with weight still have a load', () {
    expect(
      effectiveLoadKg(
        type: ExerciseType.durationWeight,
        usesBodyWeight: false,
        weightKg: 15,
      ),
      15,
    );
  });

  test('totals split warm-ups and skip unchecked sets', () {
    final totals = computeTotals([
      makeItem(bench, [
        makeSet(kg: 40, reps: 10, type: SetType.warmup),
        makeSet(kg: 100, reps: 5),
        makeSet(kg: 80, reps: 5, type: SetType.drop),
        makeSet(kg: 100, reps: 5, done: false),
      ]),
      makeItem(plank, [makeSet(seconds: 60)]),
    ]);
    expect(
      totals,
      const WorkoutTotals(
        workingVolumeKg: 900,
        warmupVolumeKg: 400,
        workingSets: 3,
        warmupSets: 1,
      ),
    );
    expect(totals.volumeKg(includeWarmups: true), 1300);
    expect(totals.sets(includeWarmups: false), 3);
  });

  test('only warm-ups depend on the statistics setting', () {
    for (final type in SetType.values) {
      expect(countsInStats(type, includeWarmups: true), isTrue);
      expect(
        countsInStats(type, includeWarmups: false),
        type != SetType.warmup,
      );
    }
  });

  group('Epley', () {
    test('returns the load at one rep', () => expect(epley1Rm(100, 1), 100));
    test('uses the formula from 2 to 12 reps', () {
      expect(epley1Rm(100, 6), closeTo(120, 1e-9));
      expect(epley1Rm(100, 12), closeTo(140, 1e-9));
    });
    test('skips 0 and 13 reps', () {
      expect(epley1Rm(100, 0), isNull);
      expect(epley1Rm(100, 13), isNull);
    });
    test('needs a load and reps', () {
      expect(epley1Rm(null, 5), isNull);
      expect(epley1Rm(100, null), isNull);
    });
  });
}
