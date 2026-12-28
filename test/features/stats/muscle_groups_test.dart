import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/stats/application/muscle_groups.dart';
import 'package:yakada/features/stats/application/stats_providers.dart';

void main() {
  test('every muscle belongs to one group or counts as ungrouped', () {
    final grouped = [for (final g in MuscleGroup.values) ...g.muscles];
    expect(grouped.toSet(), hasLength(grouped.length));
    for (final muscle in Muscle.values) {
      expect(
        ungroupedSets({muscle: 2}),
        grouped.contains(muscle) ? 0 : 2,
        reason: muscle.name,
      );
    }
  });

  test('shares ignore ungrouped sets and add up to 1', () {
    final shares = groupShares({
      Muscle.chest: 3,
      Muscle.lats: 4,
      Muscle.traps: 2,
      Muscle.biceps: 1,
      Muscle.cardio: 50,
    });
    expect(shares[MuscleGroup.chest], closeTo(0.3, 1e-9));
    expect(shares[MuscleGroup.back], closeTo(0.6, 1e-9));
    expect(shares.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
  });

  test('shares without training are zero, not NaN', () {
    expect(groupShares({Muscle.cardio: 1}).values, everyElement(0));
  });

  test('the previous period ends right before the range starts', () {
    for (final range in StatsRange.values) {
      final now = range.range(20000);
      final before = range.previous(20000);
      if (range == StatsRange.all) {
        expect((now.from, before), (null, null));
      } else {
        expect(now.to! - now.from! + 1, range.days);
        expect(before!.to, now.from! - 1);
        expect(before.to! - before.from! + 1, range.days);
      }
    }
  });
}
