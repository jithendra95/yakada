import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

void main() {
  Future<String> logBench(TestEnv env, double kg, DateTime at) =>
      env.logWorkout([
        makeItem(bench, [makeSet(kg: kg, reps: 1)]),
      ], startedAt: at);

  Future<int> recordCount(TestEnv env, String id) async =>
      (await env.workouts.getDetail(id))!.workout.recordCount;

  test('pages have no gaps when workouts share a start time', () async {
    final env = await createEnv();
    final same = DateTime(2025, 5, 1, 9);
    final ids = <String>{
      for (var i = 0; i < 5; i++) await logBench(env, 60, same),
      await logBench(env, 60, DateTime(2025, 5, 2)),
      await logBench(env, 60, DateTime(2025, 4, 30)),
    };
    final seen = <Workout>[];
    ({DateTime startedAt, String id})? cursor;
    while (true) {
      final page = await env.workouts.page(before: cursor, limit: 2);
      if (page.isEmpty) break;
      seen.addAll(page.map((s) => s.workout));
      cursor = (startedAt: seen.last.startedAt, id: seen.last.id);
    }
    expect(seen, hasLength(7));
    expect(seen.map((w) => w.id).toSet(), ids);
    expect(seen.first.startedAt, DateTime(2025, 5, 2));
    expect(seen.last.startedAt, DateTime(2025, 4, 30));
  });

  test('summaries preview the first exercises', () async {
    final env = await createEnv();
    await env.logWorkout([
      for (final e in [bench, squat, pushUp, pullUp, plank])
        makeItem(e, [
          makeSet(kg: 10, reps: 5, seconds: 30),
          makeSet(kg: 10, reps: 5, seconds: 30),
        ]),
    ]);
    final summary = (await env.workouts.page()).single;
    expect(summary.exerciseCount, 5);
    expect(summary.preview, hasLength(4));
    expect(summary.preview.first, (
      exerciseId: bench.id,
      name: bench.name,
      sets: 2,
    ));
  });

  test('the active workout stays out of completed data', () async {
    final env = await createEnv();
    final id = await env.active.startEmpty();
    expect(await env.workouts.page(), isEmpty);
    expect(await env.workouts.count(), 0);
    expect(await env.workouts.trainedDays(), isEmpty);
    expect(await env.workouts.getDetail(id), isNull);
    await env.workouts.delete(id);
    expect(await env.active.load(), isNotNull);
  });

  test('trained days and day lookups use inclusive local days', () async {
    final env = await createEnv();
    await logBench(env, 60, DateTime(2025, 5, 1, 0, 5));
    await logBench(env, 60, DateTime(2025, 5, 1, 23, 55));
    await logBench(env, 60, DateTime(2025, 5, 3, 12));
    final first = epochDayOf(DateTime(2025, 5, 1));
    expect(await env.workouts.trainedDays(), {first, first + 2});
    expect(await env.workouts.trainedDays(fromDay: first, toDay: first), {
      first,
    });
    expect(await env.workouts.trainedDays(fromDay: first + 1), {first + 2});
    expect(await env.workouts.onDay(first), hasLength(2));
    expect(await env.workouts.onDay(first + 1), isEmpty);
    expect(await env.workouts.count(), 3);
  });

  test('deleting a workout promotes later records', () async {
    final env = await createEnv();
    await logBench(env, 80, DateTime(2025, 5, 1));
    final best = await logBench(env, 100, DateTime(2025, 5, 2));
    final later = await logBench(env, 90, DateTime(2025, 5, 3));
    expect(await recordCount(env, later), 0);
    final revision = env.historyRevision;
    await env.workouts.delete(best);
    expect(env.historyRevision, revision + 1);
    expect(await recordCount(env, later), 4);
  });

  test('an edit recomputes totals and records of other workouts', () async {
    final env = await createEnv();
    await logBench(env, 80, DateTime(2025, 5, 1));
    final edited = await logBench(env, 100, DateTime(2025, 5, 2));
    final later = await logBench(env, 90, DateTime(2025, 5, 3));
    final detail = (await env.workouts.getDetail(edited))!;
    final item = detail.exercises.single;
    await env.workouts.saveEdited(
      detail.copyWith(
        workout: detail.workout.copyWith(title: 'Edited'),
        exercises: [
          item.copyWith(
            sets: [
              item.sets.single.copyWith(
                values: const SetValues(weightKg: 85, reps: 1),
              ),
              makeSet(kg: 85, reps: 1),
            ],
          ),
        ],
      ),
    );
    final saved = (await env.workouts.getDetail(edited))!;
    expect(saved.workout.title, 'Edited');
    expect(saved.workout.totals.workingVolumeKg, 170);
    expect(saved.exercises.single.sets.map((s) => s.position), [0, 1]);
    // The later session beats 85 kg now, but not the session volume of 170.
    expect(await recordCount(env, later), 3);
  });

  test('replacing an exercise in an edit clears its old records', () async {
    final env = await createEnv();
    final id = await logBench(env, 100, DateTime(2025, 5, 2));
    final detail = (await env.workouts.getDetail(id))!;
    await env.workouts.saveEdited(
      detail.copyWith(
        exercises: [
          makeItem(squat, [makeSet(kg: 120, reps: 3)]),
        ],
      ),
    );
    final bests = await env.active.bests([bench.id, squat.id]);
    expect(bests[bench.id]!.isEmpty, isTrue);
    expect(bests[squat.id]!.values[RecordKind.heaviestWeight], 120);
  });

  test('a new start date moves the day and the record order', () async {
    final env = await createEnv();
    final a = await logBench(env, 80, DateTime(2025, 5, 1));
    final b = await logBench(env, 100, DateTime(2025, 5, 2));
    final detail = (await env.workouts.getDetail(b))!;
    final moved = DateTime(2025, 4, 1);
    await env.workouts.saveEdited(
      detail.copyWith(workout: detail.workout.copyWith(startedAt: moved)),
    );
    final saved = (await env.workouts.getDetail(b))!;
    expect(saved.workout.day, epochDayOf(moved));
    expect(saved.records.every((r) => r.isBaseline), isTrue);
    expect((await env.workouts.getDetail(a))!.records, isEmpty);
  });

  test('only completed workouts can be edited', () async {
    final env = await createEnv();
    await env.active.startEmpty();
    final active = (await env.active.load())!;
    await expectLater(env.workouts.saveEdited(active), throwsStateError);
  });

  test('the warm-up setting recomputes records', () async {
    final env = await createEnv();
    await logBench(env, 80, DateTime(2025, 5, 1));
    final id = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 90, reps: 1, type: SetType.warmup)]),
    ], startedAt: DateTime(2025, 5, 2));
    expect(await recordCount(env, id), 0);
    final settings = env.container.read(settingsProvider.notifier);
    final revision = env.historyRevision;
    await settings.update((s) => s.copyWith(includeWarmups: true));
    expect(await recordCount(env, id), 4);
    expect(env.historyRevision, revision + 1);
    await settings.update((s) => s.copyWith(includeWarmups: false));
    expect(await recordCount(env, id), 0);
  });
}
