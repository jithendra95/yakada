import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

void main() {
  Future<List<(String, String?)>> order(TestEnv env) async => [
    for (final r in await env.routines.watchRoutines().first)
      (r.routine.name, r.routine.folderId),
  ];

  test(
    'save and reload keeps rep ranges, supersets, rest, and notes',
    () async {
      final env = await createEnv();
      final base = makeRoutine({bench: 2, squat: 1});
      final detail = base.copyWith(
        exercises: [
          base.exercises[0].copyWith(
            supersetGroup: () => 1,
            restSeconds: () => 0,
            notes: () => 'Pause on the chest.',
          ),
          base.exercises[1].copyWith(supersetGroup: () => 1),
        ],
      );
      expect(await env.routines.save(detail), 'r1');
      expect(await env.routines.getDetail('r1'), detail);
    },
  );

  test('saving again replaces the children and sets positions', () async {
    final env = await createEnv();
    final detail = makeRoutine({bench: 2, squat: 1});
    await env.routines.save(detail);
    await env.routines.save(
      detail.copyWith(exercises: detail.exercises.reversed.toList()),
    );
    final saved = (await env.routines.getDetail('r1'))!;
    expect(saved.exercises.map((e) => e.exercise.id), [squat.id, bench.id]);
    expect(saved.exercises.map((e) => e.position), [0, 1]);
    expect(await env.db.select(env.db.routineSets).get(), hasLength(3));
  });

  test('empty IDs get new values and lone supersets dissolve', () async {
    final env = await createEnv();
    final id = await env.routines.save(
      const RoutineDetail(
        routine: Routine(id: '', name: 'New'),
        exercises: [
          RoutineExercise(
            id: '',
            exercise: bench,
            supersetGroup: 4,
            sets: [RoutineSet(id: ''), RoutineSet(id: '')],
          ),
        ],
      ),
    );
    final saved = (await env.routines.getDetail(id))!;
    expect(id, isNotEmpty);
    expect(saved.exercises.single.sets, hasLength(2));
    expect(saved.exercises.single.supersetGroup, isNull);
  });

  test('duplicate copies the content under new IDs', () async {
    final env = await createEnv();
    await env.routines.save(makeRoutine({bench: 2}));
    final copy =
        (await env.routines.getDetail(await env.routines.duplicate('r1')))!;
    expect(copy.routine.name, 'Push day (copy)');
    expect(copy.exercises.single.id, isNot('r1_re0'));
    expect(copy.exercises.single.sets, hasLength(2));
    expect(await env.routines.watchRoutines().first, hasLength(2));
  });

  test('moves routines between and within folders', () async {
    final env = await createEnv();
    for (final name in ['A', 'B', 'C']) {
      await env.routines.save(makeRoutine({bench: 1}, id: name, name: name));
    }
    await env.routines.moveRoutine('C', position: 0);
    expect(await order(env), [('C', null), ('A', null), ('B', null)]);
    final folder = await env.routines.createFolder('Plan');
    await env.routines.moveRoutine('A', folderId: folder, position: 9);
    final all = await env.routines.watchRoutines().first;
    final a = all.firstWhere((r) => r.routine.id == 'A').routine;
    expect((a.folderId, a.position), (folder, 0));
    expect(
      all
          .where((r) => r.routine.folderId == null)
          .map((r) => r.routine.position),
      [0, 1],
    );
  });

  test('deleting a folder keeps its routines', () async {
    final env = await createEnv();
    final folder = await env.routines.createFolder('Plan');
    await env.routines.save(makeRoutine({bench: 1}, id: 'A', name: 'A'));
    await env.routines.save(
      makeRoutine({bench: 1}, id: 'B', name: 'B', folderId: folder),
    );
    await env.routines.deleteFolder(folder);
    expect(await order(env), [('A', null), ('B', null)]);
    expect(await env.routines.watchFolders().first, isEmpty);
  });

  test('folders can be renamed, collapsed, and reordered', () async {
    final env = await createEnv();
    final a = await env.routines.createFolder('A');
    final b = await env.routines.createFolder('B');
    await env.routines.renameFolder(a, 'Alpha');
    await env.routines.setFolderExpanded(a, false);
    await env.routines.reorderFolders([b, a]);
    expect(await env.routines.watchFolders().first, [
      RoutineFolder(id: b, name: 'B', position: 0),
      RoutineFolder(id: a, name: 'Alpha', position: 1, isExpanded: false),
    ]);
  });

  test('summaries show exercise names and the last session', () async {
    final env = await createEnv();
    await env.routines.save(makeRoutine({bench: 1, squat: 1}));
    expect(
      (await env.routines.watchRoutines().first).single.lastPerformed,
      isNull,
    );
    final date = DateTime(2025, 5, 20, 9);
    await env.logWorkout(
      [
        makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      ],
      routineId: 'r1',
      startedAt: date,
    );
    final summary = (await env.routines.watchRoutines().first).single;
    expect(summary.exerciseNames, [bench.name, squat.name]);
    expect(summary.lastPerformed, date);
  });

  test('the routines provider refreshes when a workout finishes', () async {
    final env = await createEnv();
    await env.routines.save(makeRoutine({bench: 1}));
    env.container.listen(routinesProvider, (_, _) {});
    await env.container.read(routinesProvider.future);
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)]),
    ], routineId: 'r1');
    await Future<void>.delayed(Duration.zero);
    final routines = await env.container.read(routinesProvider.future);
    expect(routines.single.lastPerformed, isNotNull);
  });

  test('a workout becomes an unsaved draft', () async {
    final env = await createEnv();
    final id = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 60, reps: 5)], restSeconds: 45),
    ], title: 'Friday');
    final draft = await env.routines.draftFromWorkout(id);
    expect(draft.routine.name, 'Friday');
    expect(draft.exercises.single.restSeconds, 45);
    expect(
      draft.exercises.single.sets.single.targets,
      const SetTargets(weightKg: 60, repsMin: 5, repsMax: 5),
    );
    expect(await env.routines.watchRoutines().first, isEmpty);
  });

  test('updating from a workout keeps rep ranges and routine notes', () async {
    final env = await createEnv();
    final base = makeRoutine({bench: 1, squat: 1});
    await env.routines.save(
      base.copyWith(
        exercises: [
          base.exercises[0].copyWith(notes: () => 'Slow'),
          base.exercises[1],
        ],
      ),
    );
    final workout = await env.logWorkout([
      makeItem(plank, [makeSet(seconds: 60)], notes: 'Today only'),
      makeItem(bench, [makeSet(kg: 70, reps: 9), makeSet(kg: 70, reps: 7)]),
    ], routineId: 'r1');
    await env.routines.updateFromWorkout('r1', workout);
    final saved = (await env.routines.getDetail('r1'))!;
    expect(saved.routine.name, 'Push day');
    expect(saved.exercises.map((e) => e.exercise.id), [plank.id, bench.id]);
    expect(saved.exercises.map((e) => e.notes), [null, 'Slow']);
    expect(saved.exercises[1].sets.map((s) => s.targets), const [
      SetTargets(weightKg: 70, repsMin: 8, repsMax: 12),
      SetTargets(weightKg: 70, repsMin: 7, repsMax: 7),
    ]);
  });

  test('updateFromWorkout keeps rep ranges below added warm-ups', () async {
    final env = await createEnv();
    await env.routines.save(makeRoutine({bench: 2}));
    final workout = await env.logWorkout([
      makeItem(bench, [
        makeSet(kg: 40, reps: 5, type: SetType.warmup),
        makeSet(kg: 60, reps: 3, type: SetType.warmup),
        makeSet(kg: 80, reps: 9),
        makeSet(kg: 80, reps: 8),
        makeSet(kg: 80, reps: 7),
      ]),
    ], routineId: 'r1');
    await env.routines.updateFromWorkout('r1', workout);
    final sets = (await env.routines.getDetail('r1'))!.exercises.single.sets;
    expect(sets.map((s) => (s.type, s.targets.repsMin, s.targets.repsMax)), [
      (SetType.warmup, 5, 5),
      (SetType.warmup, 3, 3),
      (SetType.normal, 8, 12),
      (SetType.normal, 8, 12),
      (SetType.normal, 7, 7),
    ]);
  });

  test('starter templates resolve exercises and insert as new', () async {
    final env = await createEnv();
    final first = (await env.routines.starterTemplates()).single;
    expect(first.exercises.map((e) => e.exercise.id), [bench.id, plank.id]);
    expect(first.exercises.first.sets.first.type, SetType.warmup);
    await env.routines.save(first);
    await env.routines.save((await env.routines.starterTemplates()).single);
    expect(await env.routines.watchRoutines().first, hasLength(2));
  });
}
