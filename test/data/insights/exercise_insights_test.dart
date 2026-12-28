import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/insights/drift_exercise_insights_repository.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/big_history.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  ExerciseInsightsRepository insights() =>
      env.container.read(exerciseInsightsRepositoryProvider);
  DateTime day(int d) => DateTime(2025, 5, d, 10);
  Future<String> log(Exercise e, int d, List<WorkoutSet> sets) =>
      env.logWorkout([makeItem(e, sets)], startedAt: day(d), title: 'Day $d');
  Future<List<double>> values(
    Exercise e,
    ExerciseMetric metric, {
    int? fromDay,
  }) async => [
    for (final p in await insights().series(e.id, metric, fromDay: fromDay))
      p.value,
  ];

  setUp(() async => env = await createEnv());

  group('series', () {
    test('weight and reps metrics, oldest first, without warm-ups', () async {
      await log(bench, 2, [
        makeSet(kg: 200, reps: 1, type: SetType.warmup),
        makeSet(kg: 100, reps: 5),
        makeSet(kg: 80, reps: 10),
      ]);
      await log(bench, 1, [makeSet(kg: 60, reps: 10)]);
      expect(await values(bench, ExerciseMetric.heaviestWeight), [60, 100]);
      expect(await values(bench, ExerciseMetric.bestSetVolume), [600, 800]);
      expect(await values(bench, ExerciseMetric.sessionVolume), [600, 1300]);
      expect(await values(bench, ExerciseMetric.totalReps), [10, 15]);
      final e1rm = await values(bench, ExerciseMetric.bestE1rm);
      expect(e1rm.last, closeTo(100 * (1 + 5 / 30), 1e-9));
    });

    test('counts warm-ups when the setting is on', () async {
      await env.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(includeWarmups: true));
      await log(bench, 1, [
        makeSet(kg: 40, reps: 10, type: SetType.warmup),
        makeSet(kg: 60, reps: 10),
      ]);
      expect(await values(bench, ExerciseMetric.sessionVolume), [1000]);
    });

    test('every type has values for each of its metrics', () async {
      await env.measurements.save(
        MeasurementEntry(
          day: epochDayOf(day(1)),
          values: const {BodyMetric.bodyWeight: 80},
        ),
      );
      final set = makeSet(kg: 20, reps: 5, seconds: 600, metres: 2000);
      for (final e in fixtureExercises) {
        final fields = e.type.fields;
        await log(e, 1, [
          set.copyWith(
            id: 'only_${e.id}',
            values: SetValues(
              weightKg: fields.contains(SetField.weight) ? 20 : null,
              reps: fields.contains(SetField.reps) ? 5 : null,
              durationS: fields.contains(SetField.duration) ? 600 : null,
              distanceM: fields.contains(SetField.distance) ? 2000 : null,
            ),
          ),
        ]);
        for (final metric in e.type.metrics) {
          expect(
            await values(e, metric),
            hasLength(1),
            reason: '${e.name} ${metric.name}',
          );
        }
      }
      expect(await values(running, ExerciseMetric.bestPace), [300]);
      expect(await values(weightedPullUp, ExerciseMetric.sessionVolume), [500]);
    });

    test('best pace takes the fastest set and skips zero distances', () async {
      await log(running, 1, [
        makeSet(metres: 1000, seconds: 300),
        makeSet(metres: 1000, seconds: 240),
        makeSet(metres: 0, seconds: 10),
      ]);
      expect(await values(running, ExerciseMetric.bestPace), [240]);
    });

    test('fromDay is inclusive', () async {
      for (final d in [1, 2, 3]) {
        await log(bench, d, [makeSet(kg: d * 10, reps: 1)]);
      }
      expect(
        await values(
          bench,
          ExerciseMetric.heaviestWeight,
          fromDay: epochDayOf(day(2)),
        ),
        [20, 30],
      );
    });

    test('ignores the active workout and unchecked sets', () async {
      await log(bench, 1, [
        makeSet(kg: 60, reps: 10),
        makeSet(kg: 300, reps: 1, done: false),
      ]);
      await env.active.startEmpty();
      await env.active.upsertExercises([makeItem(bench, const [], id: 'live')]);
      await env.active.upsertSets({
        'live': [makeSet(kg: 500, reps: 1)],
      });
      expect(await values(bench, ExerciseMetric.heaviestWeight), [60]);
      expect(await insights().history(bench.id), hasLength(1));
      expect(await insights().bestWeightByReps(bench.id), hasLength(1));
    });
  });

  group('history', () {
    test('pages newest first with sets in order, warm-ups included', () async {
      for (var d = 1; d <= 5; d++) {
        await log(bench, d, [
          makeSet(kg: 20, reps: 10, type: SetType.warmup),
          makeSet(kg: 50.0 + d, reps: 5),
          makeSet(kg: 40, reps: 8),
        ]);
      }
      final first = await insights().history(bench.id, limit: 2);
      expect([for (final s in first) s.title], ['Day 5', 'Day 4']);
      expect(
        [for (final s in first.first.sets) s.values.weightKg],
        [20, 55, 40],
      );
      final next = await insights().history(
        bench.id,
        before: first.last.startedAt,
        limit: 10,
      );
      expect([for (final s in next) s.title], ['Day 3', 'Day 2', 'Day 1']);
    });

    test('a page never splits sessions with equal start times', () async {
      for (var i = 0; i < 3; i++) {
        await log(bench, 1, [makeSet(kg: 50, reps: 5)]);
      }
      expect(await insights().history(bench.id, limit: 2), hasLength(3));
    });

    test('merges an exercise that a workout holds twice', () async {
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 60, reps: 5)]),
        makeItem(squat, [makeSet(kg: 90, reps: 5)]),
        makeItem(bench, [makeSet(kg: 50, reps: 8)]),
      ]);
      final session = (await insights().history(bench.id)).single;
      expect([for (final s in session.sets) s.values.weightKg], [60, 50]);
    });
  });

  test(
    'currentRecords returns the best of each kind and its workout',
    () async {
      final first = await log(bench, 1, [makeSet(kg: 100, reps: 1)]);
      final second = await log(bench, 2, [makeSet(kg: 80, reps: 10)]);
      await log(bench, 3, [makeSet(kg: 50, reps: 5)]);
      final records = await insights().currentRecords(bench.id);
      expect([for (final r in records) r.kind], bench.type.recordKinds);
      expect(records.first.value, 100);
      expect(records.first.workoutId, first);
      expect(records.skip(1).map((r) => r.workoutId).toSet(), {second});
      expect(await insights().currentRecords('nope'), isEmpty);
    },
  );

  group('bestWeightByReps', () {
    test('keeps the heaviest weight and its first date', () async {
      final first = await log(bench, 1, [
        makeSet(kg: 100, reps: 5),
        makeSet(kg: 90, reps: 8),
      ]);
      await log(bench, 2, [
        makeSet(kg: 100, reps: 5),
        makeSet(kg: 70, reps: 8),
        makeSet(kg: 150, reps: 3, type: SetType.warmup),
      ]);
      final best = await insights().bestWeightByReps(bench.id);
      expect(best, [
        (reps: 5, weightKg: 100.0, date: day(1), workoutId: first),
        (reps: 8, weightKg: 90.0, date: day(1), workoutId: first),
      ]);
    });

    test('is empty for assisted exercises', () async {
      await log(assistedDip, 1, [makeSet(kg: 20, reps: 8)]);
      expect(await insights().bestWeightByReps(assistedDip.id), isEmpty);
    });
  });

  test('routineVolume returns the latest sessions, oldest first', () async {
    final id = await env.routines.save(makeRoutine({bench: 1}));
    for (final d in [1, 2, 3]) {
      await env.logWorkout(
        [
          makeItem(bench, [makeSet(kg: d * 10, reps: 10)]),
        ],
        startedAt: day(d),
        routineId: id,
      );
    }
    await log(bench, 4, [makeSet(kg: 500, reps: 1)]);
    final points = await insights().routineVolume(id, limit: 2);
    expect([for (final p in points) p.value], [200, 300]);
  });

  test('1,500 workouts: history uses indexes, series stays complete', () async {
    await insertBigHistory(env.db);
    final plan =
        await env.db
            .customSelect(
              'EXPLAIN QUERY PLAN '
              '${DriftExerciseInsightsRepository.sessionsSql(hasCursor: true)}',
              variables: [
                Variable.withString(bench.id),
                Variable.withInt(20),
                Variable.withInt(0),
              ],
            )
            .get();
    final text = plan.map((r) => r.read<String>('detail')).join('\n');
    expect(text, contains('workout_exercises_exercise'));
    expect(text, isNot(matches(RegExp(r'SCAN (s|we|w|workout)\b'))));
    expect(await insights().history(bench.id), hasLength(20));
    expect(await values(bench, ExerciseMetric.heaviestWeight), hasLength(1500));
  });
}
