import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/data/stats/drift_stats_repository.dart';
import 'package:yakada/data/stats/stats_buckets.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/big_history.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

int day(int y, int m, int d) => epochDayOf(DateTime(y, m, d));

void main() {
  StatsRepository statsOf(TestEnv env) =>
      env.container.read(statsRepositoryProvider);

  /// One working bench set of 100 kg × [reps].
  Future<String> logBench(TestEnv env, DateTime at, {int reps = 5}) =>
      env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: reps)]),
      ], startedAt: at);

  group('totals', () {
    test('sum workouts, time, volume, sets, reps, and records', () async {
      final env = await createEnv();
      await logBench(env, DateTime(2025, 5, 1, 9));
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 110, reps: 5), makeSet(kg: 100, reps: 3)]),
        makeItem(plank, [makeSet(seconds: 60)]),
      ], startedAt: DateTime(2025, 5, 2, 9));
      final totals = await statsOf(env).totals();
      expect(totals.workouts, 2);
      expect(totals.durationS, 7200);
      expect(totals.volumeKg, 500 + 550 + 300);
      expect(totals.sets, 4);
      expect(totals.reps, 13);
      // Weight, 1RM, set volume, and session volume beat the first workout.
      expect(totals.records, 4);
    });

    test('ignore the active workout and unchecked sets', () async {
      final env = await createEnv();
      await env.logWorkout([
        makeItem(bench, [
          makeSet(kg: 100, reps: 5),
          makeSet(kg: 100, reps: 5, done: false),
        ]),
      ]);
      await env.active.startEmpty();
      final item = makeItem(squat, [makeSet(kg: 200, reps: 5)]);
      await env.active.upsertExercises([item]);
      await env.active.upsertSets({item.id: item.sets});

      final stats = statsOf(env);
      final totals = await stats.totals();
      expect((totals.workouts, totals.sets, totals.volumeKg), (1, 1, 500));
      expect(await stats.setsPerMuscle(), {
        Muscle.chest: 1,
        Muscle.shoulders: 0.5,
        Muscle.triceps: 0.5,
      });
      expect((await stats.topExercises()).single.exercise, bench);
    });

    test('ignore an unchecked set that an edit left behind', () async {
      final env = await createEnv();
      final id = await logBench(env, fixtureNow);
      final detail = (await env.workouts.getDetail(id))!;
      final item = detail.exercises.single;
      await env.workouts.saveEdited(
        detail.copyWith(
          exercises: [
            item.copyWith(
              sets: [...item.sets, makeSet(kg: 100, reps: 9, done: false)],
            ),
          ],
        ),
      );
      final totals = await statsOf(env).totals();
      expect((totals.sets, totals.reps), (1, 5));
      expect((await statsOf(env).setsPerMuscle())[Muscle.chest], 1);
    });

    test('use inclusive local days', () async {
      final env = await createEnv();
      await logBench(env, DateTime(2025, 5, 1, 23, 59));
      await logBench(env, DateTime(2025, 5, 2, 0, 1));
      await logBench(env, DateTime(2025, 5, 3, 0, 1));
      final stats = statsOf(env);
      Future<int> count(int from, int to) async =>
          (await stats.totals(
            fromDay: day(2025, 5, from),
            toDay: day(2025, 5, to),
          )).workouts;
      expect(await count(1, 1), 1);
      expect(await count(1, 2), 2);
      expect(await count(2, 3), 2);
      expect(await count(4, 9), 0);
    });

    for (final include in [true, false]) {
      test('warm-ups count only with the setting: $include', () async {
        final env = await createEnv(
          settings: AppSettings(includeWarmups: include),
        );
        await env.logWorkout([
          makeItem(bench, [
            makeSet(kg: 40, reps: 10, type: SetType.warmup),
            makeSet(kg: 100, reps: 5),
            makeSet(kg: 80, reps: 5, type: SetType.drop),
          ]),
        ]);
        final stats = statsOf(env);
        final totals = await stats.totals();
        expect(totals.sets, include ? 3 : 2);
        expect(totals.reps, include ? 20 : 10);
        expect(totals.volumeKg, include ? 1300 : 900);
        expect((await stats.setsPerMuscle())[Muscle.chest], include ? 3 : 2);
        expect((await stats.topExercises()).single.sets, include ? 3 : 2);
      });
    }
  });

  group('series', () {
    test('weeks follow the first weekday and fill gaps', () async {
      // Sunday 1 June and Monday 2 June share a week only if it starts Sunday.
      Future<List<(int, int)>> weeks(int firstWeekday) async {
        final env = await createEnv(
          settings: AppSettings(firstWeekday: firstWeekday),
        );
        await logBench(env, DateTime(2025, 6, 1, 12));
        await logBench(env, DateTime(2025, 6, 2, 12));
        await logBench(env, DateTime(2025, 6, 17, 12));
        return [
          for (final b in await statsOf(env).series(StatsBucket.week))
            (b.bucketStart, b.totals.workouts),
        ];
      }

      expect(await weeks(DateTime.monday), [
        (day(2025, 5, 26), 1),
        (day(2025, 6, 2), 1),
        (day(2025, 6, 9), 0),
        (day(2025, 6, 16), 1),
      ]);
      expect(await weeks(DateTime.sunday), [
        (day(2025, 6, 1), 2),
        (day(2025, 6, 8), 0),
        (day(2025, 6, 15), 1),
      ]);
    });

    test('months and years split at their edges', () async {
      final env = await createEnv();
      await logBench(env, DateTime(2024, 12, 31, 23, 59));
      await logBench(env, DateTime(2025, 1, 1, 0, 1));
      final stats = statsOf(env);
      expect(
        [
          for (final b in await stats.series(StatsBucket.month))
            (b.bucketStart, b.totals.workouts),
        ],
        [(day(2024, 12, 1), 1), (day(2025, 1, 1), 1)],
      );
      expect(
        [
          for (final b in await stats.series(StatsBucket.year))
            (b.bucketStart, b.totals.workouts),
        ],
        [(day(2024, 1, 1), 1), (day(2025, 1, 1), 1)],
      );
    });

    test('a closed range returns empty buckets without data', () async {
      final env = await createEnv();
      final stats = statsOf(env);
      expect(await stats.series(StatsBucket.week), isEmpty);
      final months = await stats.series(
        StatsBucket.month,
        fromDay: day(2025, 1, 15),
        toDay: day(2025, 3, 1),
      );
      expect(months.map((m) => m.bucketStart), [
        day(2025, 1, 1),
        day(2025, 2, 1),
        day(2025, 3, 1),
      ]);
      expect(months.every((m) => m.totals == const PeriodTotals()), isTrue);
    });

    test('muscle series adds up to the sets per muscle', () async {
      final env = await createEnv();
      for (final (d, sets) in [(5, 3), (12, 2), (26, 4)]) {
        await env.logWorkout([
          makeItem(pullUp, [for (var i = 0; i < sets; i++) makeSet(reps: 8)]),
        ], startedAt: DateTime(2025, 5, d, 9));
      }
      final stats = statsOf(env);
      final series = await stats.muscleSeries(StatsBucket.week);
      expect(series.map((b) => b.sets[Muscle.lats] ?? 0), [3, 2, 0, 4]);
      expect(series.map((b) => b.sets[Muscle.biceps] ?? 0), [1.5, 1, 0, 2]);
      final total = await stats.setsPerMuscle(fromDay: day(2025, 5, 12));
      expect(total, {Muscle.lats: 6, Muscle.biceps: 3});
    });
  });

  test('top exercises rank by workouts, then by sets', () async {
    final env = await createEnv();
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      makeItem(squat, [for (var i = 0; i < 9; i++) makeSet(kg: 60, reps: 5)]),
      makeItem(plank, [makeSet(seconds: 30), makeSet(seconds: 30)]),
    ], startedAt: DateTime(2025, 5, 1));
    // The same exercise twice in one workout counts as one workout.
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
    ], startedAt: DateTime(2025, 5, 8));
    final stats = statsOf(env);
    expect(
      [
        for (final t in await stats.topExercises())
          (t.exercise.id, t.workouts, t.sets),
      ],
      [(bench.id, 2, 3), (squat.id, 1, 9), (plank.id, 1, 2)],
    );
    expect(await stats.topExercises(limit: 1), hasLength(1));
    expect((await stats.topExercises(fromDay: day(2025, 5, 2))).single.sets, 2);
  });

  test('edits and deletes change the statistics', () async {
    final env = await createEnv();
    await logBench(env, DateTime(2025, 5, 1));
    final id = await logBench(env, DateTime(2025, 5, 8), reps: 8);
    expect((await statsOf(env).totals()).records, greaterThan(0));
    final detail = (await env.workouts.getDetail(id))!;
    await env.workouts.saveEdited(
      detail.copyWith(
        workout: detail.workout.copyWith(startedAt: DateTime(2025, 4, 1)),
      ),
    );
    final april = await statsOf(env).totals(toDay: day(2025, 4, 30));
    expect((april.workouts, april.reps, april.records), (1, 8, 0));
    await env.workouts.delete(id);
    expect((await statsOf(env).totals()).workouts, 1);
  });

  test('recent statistics use the day index on a long history', () async {
    final env = await createEnv();
    await insertBigHistory(env.db);
    final plan =
        await env.db
            .customSelect(
              'EXPLAIN QUERY PLAN ${DriftStatsRepository.setsPerExerciseSql(hasFrom: true, hasTo: false, includeWarmups: false)}',
              variables: [Variable.withInt(epochDayOf(fixtureNow) - 6)],
            )
            .get();
    final text = plan.map((r) => r.read<String>('detail')).join('\n');
    expect(text, contains('workouts_day'));
    expect(text, contains('workout_exercises_workout'));
    expect(text, contains('workout_sets_exercise'));
    // Four workouts in seven days, three working sets of each exercise.
    final sets = await statsOf(
      env,
    ).setsPerMuscle(fromDay: epochDayOf(fixtureNow) - 6);
    expect(sets[Muscle.quadriceps], 12);
  });

  test('shiftBucket crosses year ends', () {
    expect(
      shiftBucket(StatsBucket.month, day(2025, 1, 1), -1),
      day(2024, 12, 1),
    );
    expect(shiftBucket(StatsBucket.year, day(2025, 1, 1), 1), day(2026, 1, 1));
  });
}
