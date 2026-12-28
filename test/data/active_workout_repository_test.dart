import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

void main() {
  test('an empty workout starts with a running clock', () async {
    final env = await createEnv();
    final id = await env.active.startEmpty();
    final detail = (await env.active.load())!;
    expect(detail.workout.id, id);
    expect(detail.workout.isActive, isTrue);
    expect(detail.workout.title, 'Evening workout');
    expect(detail.workout.clock, SessionClock(runningSince: fixtureNow));
    expect(detail.exercises, isEmpty);
  });

  test('every start fails while a workout is active', () async {
    final env = await createEnv();
    await env.routines.save(makeRoutine({bench: 1}));
    final done = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
    ]);
    final id = await env.active.startEmpty();
    final blocked = throwsA(
      isA<ActiveWorkoutExists>().having((e) => e.workoutId, 'workoutId', id),
    );
    await expectLater(env.active.startEmpty(), blocked);
    await expectLater(env.active.startFromRoutine('r1'), blocked);
    await expectLater(env.active.startFromWorkout(done), blocked);
  });

  test('a routine becomes a workout with targets', () async {
    final env = await createEnv();
    final routine = makeRoutine({bench: 2, plank: 1});
    await env.routines.save(
      routine.copyWith(
        exercises: [
          routine.exercises[0].copyWith(
            notes: () => 'Slow',
            restSeconds: () => 150,
          ),
          routine.exercises[1],
        ],
      ),
    );
    await env.active.startFromRoutine('r1');
    final detail = (await env.active.load())!;
    expect(detail.workout.title, 'Push day');
    expect(detail.workout.routineId, 'r1');
    expect(detail.exercises.first.notes, 'Slow');
    expect(detail.exercises.first.restSeconds, 150);
    final set = detail.exercises.first.sets.first;
    expect(set.targets, const SetTargets(repsMin: 8, repsMax: 12));
    expect(set.values.isEmpty, isTrue);
    expect(set.isCompleted, isFalse);
  });

  test('repeating a workout turns its values into targets', () async {
    final env = await createEnv();
    final done = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
    ], title: 'Friday');
    await env.active.startFromWorkout(done);
    final detail = (await env.active.load())!;
    expect(detail.workout.title, 'Friday');
    final set = detail.exercises.single.sets.single;
    expect(set.targets, const SetTargets(weightKg: 60, repsMin: 5, repsMax: 5));
    expect(set.isCompleted, isFalse);
  });

  test('upserts, deletes, and header changes survive a reload', () async {
    final env = await createEnv();
    await env.active.startEmpty();
    final sets = [
      makeSet(id: 's0', kg: 61.23496995, reps: 5),
      makeSet(id: 's1', done: false, position: 1),
    ];
    final item = makeItem(bench, sets, id: 'e0');
    await env.active.upsertExercises([
      item,
      makeItem(squat, [], id: 'e1', position: 1),
    ]);
    await env.active.upsertSets({'e0': sets});
    // Updating the parent must not delete its sets.
    await env.active.upsertExercises([item.copyWith(notes: () => 'Note')]);
    await env.active.upsertSets({
      'e0': [
        sets[0].copyWith(rpe: () => 8.5, values: const SetValues(reps: 6)),
      ],
    });
    await env.active.deleteSets(['s1']);
    await env.active.deleteExercises(['e1']);
    final header = (await env.active.load())!.workout;
    await env.active.saveHeader(
      header.copyWith(
        title: 'Legs',
        startedAt: DateTime(2025, 5, 1, 7),
        clock: const SessionClock(accumulatedS: 300),
      ),
    );

    final detail = (await env.active.load())!;
    expect(detail.workout.title, 'Legs');
    expect(detail.workout.day, epochDayOf(DateTime(2025, 5, 1)));
    expect(detail.workout.clock, const SessionClock(accumulatedS: 300));
    expect(detail.exercises.single.notes, 'Note');
    final set = detail.exercises.single.sets.single;
    expect(set.values, const SetValues(reps: 6));
    expect(set.rpe, 8.5);
  });

  test('the rest timer is saved, replaced, and cleared', () async {
    final env = await createEnv();
    final id = await env.active.startEmpty();
    final timer = RestTimerState(
      workoutId: id,
      workoutExerciseId: 'e',
      setId: 's',
      endsAt: fixtureNow.add(const Duration(seconds: 90)),
      totalSeconds: 90,
    );
    await env.active.saveRestTimer(timer);
    final longer = timer.copyWith(
      endsAt: timer.endsAt.add(const Duration(seconds: 15)),
      totalSeconds: 105,
    );
    await env.active.saveRestTimer(longer);
    expect(await env.active.loadRestTimer(), longer);
    await env.active.saveRestTimer(null);
    expect(await env.active.loadRestTimer(), isNull);
    await env.active.saveRestTimer(timer);
    await env.active.discard();
    expect(await env.active.loadRestTimer(), isNull);
  });

  test('watchActiveId emits only when the workout changes', () async {
    final env = await createEnv();
    final seen = <String?>[];
    final sub = env.active.watchActiveId().listen(seen.add);
    addTearDown(sub.cancel);
    Future<void> settle() => Future.delayed(const Duration(milliseconds: 20));
    await settle();
    final id = await env.active.startEmpty();
    await settle();
    final header = (await env.active.load())!.workout;
    await env.active.saveHeader(header.copyWith(title: 'A'));
    await settle();
    await env.active.discard();
    await settle();
    expect(seen, [null, id, null]);
  });

  test('finish drops open sets and computes totals and records', () async {
    final env = await createEnv();
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 90, reps: 5)]),
    ], startedAt: DateTime(2025, 5, 1));
    final revision = env.historyRevision;
    final id = await env.logWorkout([
      makeItem(squat, [makeSet(done: false)], superset: 1),
      makeItem(bench, [
        makeSet(kg: 40, reps: 10, type: SetType.warmup),
        makeSet(done: false),
        makeSet(kg: 100, reps: 5),
      ], superset: 1),
    ], durationS: 1800);

    expect(env.historyRevision, revision + 1);
    expect(await env.active.load(), isNull);
    final detail = (await env.workouts.getDetail(id))!;
    expect(detail.workout.isActive, isFalse);
    expect(detail.workout.durationS, 1800);
    expect(
      detail.workout.totals,
      const WorkoutTotals(
        workingVolumeKg: 500,
        warmupVolumeKg: 400,
        workingSets: 1,
        warmupSets: 1,
      ),
    );
    final item = detail.exercises.single;
    expect(item.position, 0);
    expect(item.supersetGroup, isNull);
    expect(item.sets.map((s) => s.position), [0, 1]);
    expect(item.sets.last.volumeKg, 500);
    expect(item.sets.last.e1rmKg, closeTo(116.67, 0.01));
    // Weight, 1RM, set volume, and session volume.
    expect(detail.workout.recordCount, 4);
    expect(detail.records.where((r) => r.isBaseline), isEmpty);
  });

  test('finish needs a completed set and keeps the workout', () async {
    final env = await createEnv();
    await env.active.startEmpty();
    await env.active.upsertExercises([makeItem(bench, [], id: 'e')]);
    await env.active.upsertSets({
      'e': [makeSet(done: false)],
    });
    await expectLater(
      env.active.finish(
        FinishInput(title: 'T', startedAt: fixtureNow, durationS: 1),
      ),
      throwsStateError,
    );
    expect((await env.active.load())!.exercises, hasLength(1));
  });

  group('previous sets', () {
    test('any workout and same routine give different sessions', () async {
      final env = await createEnv();
      await env.routines.save(makeRoutine({bench: 1}));
      Future<void> log(double kg, int day, {String? routineId}) =>
          env.logWorkout(
            [
              makeItem(bench, [makeSet(kg: kg, reps: 5), makeSet(done: false)]),
            ],
            routineId: routineId,
            startedAt: DateTime(2025, 5, day),
          );
      await log(80, 10, routineId: 'r1');
      await log(90, 20);
      await log(70, 1, routineId: 'r1');

      final any = await env.active.previousSets([bench.id, squat.id]);
      expect(any.keys, [bench.id]);
      expect(any[bench.id]!.single.values.weightKg, 90);
      final same = await env.active.previousSets([bench.id], routineId: 'r1');
      expect(same[bench.id]!.single.values.weightKg, 80);
    });

    test('the active workout is never a previous session', () async {
      final env = await createEnv();
      await env.active.startEmpty();
      await env.active.upsertExercises([makeItem(bench, [], id: 'e')]);
      await env.active.upsertSets({
        'e': [makeSet(kg: 100, reps: 5)],
      });
      expect(await env.active.previousSets([bench.id]), isEmpty);
    });
  });

  test('bests hold the current maximum per kind', () async {
    final env = await createEnv();
    for (final (day, kg) in [(1, 80.0), (2, 100.0), (3, 90.0)]) {
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: kg, reps: 1)]),
      ], startedAt: DateTime(2025, 5, day));
    }
    final bests = await env.active.bests([bench.id, squat.id]);
    expect(bests[bench.id]!.values[RecordKind.heaviestWeight], 100);
    expect(bests[squat.id]!.isEmpty, isTrue);
  });
}
