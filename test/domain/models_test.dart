import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';

void main() {
  test('copyWith can clear nullable fields', () {
    final set = makeSet(kg: 100, reps: 5).copyWith(rpe: () => 8);
    expect(set.copyWith().rpe, 8);
    expect(set.copyWith(rpe: () => null).rpe, isNull);
    final note = bench.copyWith(pinnedNote: () => 'Arch');
    expect(note.copyWith(pinnedNote: () => null), bench);
  });

  test('equality compares nested lists by value', () {
    WorkoutDetail build() => makeWorkout([
      makeItem(bench, [makeSet(id: 's', kg: 100, reps: 5)], id: 'e'),
    ]);
    expect(build(), build());
    expect(build().hashCode, build().hashCode);
    expect(build(), isNot(build().copyWith(exercises: const [])));
  });

  test('SetValues reads and writes by field', () {
    var values = const SetValues();
    values = values.withField(SetField.weight, 100);
    values = values.withField(SetField.reps, 5);
    expect(values, const SetValues(weightKg: 100, reps: 5));
    expect(values[SetField.weight], 100);
    expect(values.withField(SetField.weight, null).weightKg, isNull);
  });

  test('RPE applies to types with reps only', () {
    expect(ExerciseType.values.where((t) => t.allowsRpe), [
      ExerciseType.weightReps,
      ExerciseType.bodyweightReps,
      ExerciseType.weightedBodyweight,
      ExerciseType.assistedBodyweight,
    ]);
  });

  group('settings JSON', () {
    test('round-trips changed values', () {
      final settings = const AppSettings().copyWith(
        weightUnit: WeightUnit.lb,
        includeWarmups: true,
        firstWeekday: 7,
        restSound: RestSound.bell,
        calculators: const CalculatorSettings().copyWith(
          kg: PlateSet.kgDefaults.copyWith(bars: [20, 25.5], selectedBar: 25.5),
          warmupScheme: const [WarmupStep(percent: 50, reps: 10)],
        ),
      );
      final json =
          jsonDecode(jsonEncode(settings.toJson())) as Map<String, Object?>;
      expect(AppSettings.fromJson(json), settings);
    });
    test('falls back to defaults for missing or invalid values', () {
      expect(AppSettings.fromJson(const {}), const AppSettings());
      expect(
        AppSettings.fromJson(const {
          'weightUnit': 'stone',
          'defaultRestSeconds': -1,
          'firstWeekday': 9,
          'vibrate': 'yes',
          'calculators': 'broken',
          'unknown': 1,
        }),
        const AppSettings(),
      );
    });
  });
}
