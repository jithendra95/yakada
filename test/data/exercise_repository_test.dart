import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/data/seed/seed_service.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

const draft = ExerciseDraft(
  name: ' Zercher Squat ',
  equipment: Equipment.barbell,
  type: ExerciseType.weightReps,
  primaryMuscle: Muscle.quadriceps,
  secondaryMuscles: [Muscle.glutes, Muscle.upperBack],
  instructions: ['Hold the bar in your elbows.'],
);

void main() {
  test('seeding restores every field, sorted by name', () async {
    final env = await createEnv();
    final all = await env.exercises.watchAll().first;
    expect(all.length, fixtureExercises.length);
    expect(all.first.name, 'Back Squat (Barbell)');
    expect(all.firstWhere((e) => e.id == bench.id), bench);
    expect((await env.exercises.getById(pullUp.id))!.usesBodyWeight, isTrue);
  });

  test('getByIds keeps the order and skips unknown IDs', () async {
    final env = await createEnv();
    final found = await env.exercises.getByIds([squat.id, 'nope', bench.id]);
    expect(found.map((e) => e.id), [squat.id, bench.id]);
  });

  test('custom exercises can be created, edited, and duplicated', () async {
    final env = await createEnv();
    final id = await env.exercises.createCustom(draft);
    final created = (await env.exercises.getById(id))!;
    expect(created.name, 'Zercher Squat');
    expect(created.isCustom, isTrue);
    expect(created.secondaryMuscles, [Muscle.upperBack, Muscle.glutes]);

    await env.exercises.updateCustom(
      id,
      draft.copyWith(name: 'Zercher', secondaryMuscles: []),
    );
    expect((await env.exercises.getById(id))!.secondaryMuscles, isEmpty);

    final copy = await env.exercises.duplicate(pullUp.id);
    final copied = (await env.exercises.getById(copy))!;
    expect(copied.name, 'Pull-up (copy)');
    expect(copied.isCustom, isTrue);
    expect(copied.usesBodyWeight, isFalse);
  });

  test('an edit refreshes the screens that show history', () async {
    final env = await createEnv();
    final id = await env.exercises.createCustom(draft);
    final before = env.historyRevision;
    await env.exercises.updateCustom(id, draft.copyWith(name: 'Zercher'));
    expect(env.historyRevision, before + 1);
    await expectLater(
      env.exercises.updateCustom(id, draft.copyWith(name: ' ')),
      throwsArgumentError,
    );
    expect(env.historyRevision, before + 1);
  });

  test('the type is locked and built-in exercises are read-only', () async {
    final env = await createEnv();
    final id = await env.exercises.createCustom(draft);
    await expectLater(
      env.exercises.updateCustom(
        id,
        draft.copyWith(type: ExerciseType.duration),
      ),
      throwsStateError,
    );
    await expectLater(
      env.exercises.updateCustom(bench.id, draft),
      throwsStateError,
    );
    await expectLater(env.exercises.archive(bench.id), throwsStateError);
    await expectLater(
      env.exercises.createCustom(draft.copyWith(name: ' ')),
      throwsArgumentError,
    );
  });

  test('an unsaved routine can still save a deleted exercise', () async {
    final env = await createEnv();
    final id = await env.exercises.createCustom(draft);
    final unsaved = makeRoutine({(await env.exercises.getById(id))!: 1});
    await env.exercises.archive(id);
    expect(await env.exercises.recentIds(), isEmpty);
    expect(
      (await env.exercises.watchAll().first).where((e) => e.id == id),
      isEmpty,
    );
    final routineId = await env.routines.save(unsaved);
    final saved = (await env.routines.getDetail(routineId))!;
    expect(saved.exercises.single.exercise.id, id);
  });

  test('a deleted exercise leaves the lists but keeps its history', () async {
    final env = await createEnv();
    final used = await env.exercises.createCustom(draft);
    final exercise = (await env.exercises.getById(used))!;
    final workout = await env.logWorkout([
      makeItem(exercise, [makeSet(kg: 60, reps: 5)]),
    ]);
    await env.exercises.archive(used);
    final visible = await env.exercises.watchAll().first;
    expect(visible.where((e) => e.id == used), isEmpty);
    final all = await env.exercises.watchAll(includeArchived: true).first;
    expect(all.firstWhere((e) => e.id == used).isArchived, isTrue);
    expect(await env.exercises.recentIds(), isEmpty);
    expect((await env.workouts.getDetail(workout))!.exercises, hasLength(1));
  });

  test('recentIds lists the latest exercises first', () async {
    final env = await createEnv();
    await env.logWorkout([
      makeItem(squat, [makeSet(kg: 60, reps: 5)]),
    ], startedAt: DateTime(2025, 5, 2));
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
    ], startedAt: DateTime(2025, 5, 1));
    expect(await env.exercises.recentIds(), [squat.id, bench.id]);
    expect(await env.exercises.recentIds(limit: 1), [squat.id]);
  });

  group('seed upgrade', () {
    SeedService seeder(TestEnv env, List<Exercise> list, int version) =>
        SeedService(
          env.db,
          loadAsset: (_) async => seedJson(list, version: version),
          derived: env.container.read(derivedDataServiceProvider),
        );

    test('updates built-ins but keeps user data', () async {
      final env = await createEnv();
      final custom = await env.exercises.createCustom(draft);
      await env.exercises.setPinnedNote(bench.id, ' Arch ');
      await env.exercises.setRestSeconds(bench.id, 180);
      final renamed = bench.copyWith(
        name: 'Bench Press',
        secondaryMuscles: [Muscle.triceps],
      );
      final added = squat.copyWith(id: 'ex_new', name: 'New');
      await seeder(env, [renamed, added], 2).ensureSeeded();

      final result = (await env.exercises.getById(bench.id))!;
      expect(result.name, 'Bench Press');
      expect(result.secondaryMuscles, [Muscle.triceps]);
      expect(result.pinnedNote, 'Arch');
      expect(result.restSeconds, 180);
      expect(await env.exercises.getById('ex_new'), isNotNull);
      expect(await env.exercises.getById(custom), isNotNull);
      expect(await env.exercises.getById(squat.id), isNotNull);
    });

    test('does nothing for the same version', () async {
      final env = await createEnv();
      await seeder(env, [bench.copyWith(name: 'Changed')], 1).ensureSeeded();
      expect((await env.exercises.getById(bench.id))!.name, bench.name);
    });

    test('recomputes history when body-weight use changes', () async {
      final env = await createEnv();
      await env.measurements.save(
        const MeasurementEntry(day: 1, values: {BodyMetric.bodyWeight: 80}),
      );
      final id = await env.logWorkout([
        makeItem(pushUp, [makeSet(reps: 10)]),
      ]);
      await seeder(env, [
        pushUp.copyWith(usesBodyWeight: true),
      ], 2).ensureSeeded();
      final detail = (await env.workouts.getDetail(id))!;
      expect(detail.workout.totals.workingVolumeKg, 800);
    });
  });

  group('constraints', () {
    test('a second active workout is rejected by the index', () async {
      final env = await createEnv();
      WorkoutsCompanion row(String id) => WorkoutsCompanion.insert(
        id: id,
        status: statusActive,
        title: 'T',
        startedAt: 0,
        day: 0,
      );
      await env.db.into(env.db.workouts).insert(row('a'));
      await expectLater(
        env.db.into(env.db.workouts).insert(row('b')),
        throwsA(anything),
      );
      await expectLater(
        env.db
            .into(env.db.workouts)
            .insert(row('c').copyWith(status: const Value('paused'))),
        throwsA(anything),
      );
    });

    test('an exercise with history cannot be deleted', () async {
      final env = await createEnv();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      ]);
      await expectLater(
        (env.db.delete(env.db.exercises)
          ..where((t) => t.id.equals(bench.id))).go(),
        throwsA(anything),
      );
    });

    test('deleting a workout removes its children', () async {
      final env = await createEnv();
      final id = await env.logWorkout([
        makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      ]);
      await (env.db.delete(env.db.workouts)
        ..where((t) => t.id.equals(id))).go();
      expect(await env.db.select(env.db.workoutExercises).get(), isEmpty);
      expect(await env.db.select(env.db.workoutSets).get(), isEmpty);
      expect(await env.db.select(env.db.personalRecords).get(), isEmpty);
    });
  });
}
