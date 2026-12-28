import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/hevy_export.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  setUp(() async => env = await createEnv());

  ImportService service() => env.container.read(importServiceProvider);

  Future<ImportPreview> import(List<String> rows) async =>
      service().importFile((await service().previewHevy(hevyCsv(rows))).file);

  Future<List<WorkoutDetail>> stored() async => [
    for (final s in await env.workouts.page())
      (await env.workouts.getDetail(s.workout.id))!,
  ];

  /// Every table, to prove that nothing changed.
  Future<String> dump() async =>
      [
        for (final table in env.db.allTables)
          (await env.db
                  .customSelect('SELECT * FROM "${table.actualTableName}"')
                  .get())
              .map((r) => r.data)
              .toList(),
      ].toString();

  final session = [
    hevyRow(exercise: 'Bench Press (Barbell)', kg: 100, reps: 5, superset: 1),
    hevyRow(
      exercise: 'Bench Press (Barbell)',
      index: 1,
      kg: 105,
      reps: 5,
      superset: 1,
      type: 'failure',
      rpe: 10,
    ),
    hevyRow(exercise: 'Pull Up', reps: 9, superset: 1),
    hevyRow(exercise: 'Zercher Squat', kg: 60, reps: 5, superset: 2),
  ];
  final later = hevyRow(
    title: 'Later',
    start: '30 Mar 2025, 09:00',
    end: '30 Mar 2025, 10:00',
    exercise: 'Bench Press (Barbell)',
    kg: 110,
    reps: 5,
  );

  test('a preview writes nothing', () async {
    final before = await dump();
    final preview = await service().previewHevy(hevyCsv([...session, later]));
    expect(await dump(), before);
    expect((preview.workouts, preview.sets, preview.duplicates), (2, 5, 0));
    expect(preview.newExercises.map((e) => e.name), ['Zercher Squat']);
    expect(preview.from, DateTime(2025, 3, 28, 17, 29));
    expect(preview.to, DateTime(2025, 3, 30, 9));
  });

  test('stores workouts with totals and records, and keeps old data', () async {
    final own = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 90, reps: 5)]),
    ], startedAt: DateTime(2025, 1, 1));
    final revision = env.historyRevision;
    await import([...session, later]);
    expect(env.historyRevision, revision + 1);

    final all = await stored();
    expect(all.map((d) => d.workout.title), ['Later', 'Leg day', 'Workout']);
    expect(all.last.workout.id, own);
    final detail = all[1];
    expect(detail.workout.durationS, 75 * 60);
    expect(detail.workout.totals.workingSets, 4);
    expect(detail.workout.totals.workingVolumeKg, 500 + 525 + 300);
    expect(detail.workout.recordCount, greaterThan(0));
    expect(detail.exercises.map((e) => e.exercise.name), [
      bench.name,
      pullUp.name,
      'Zercher Squat',
    ]);
    // A superset of one dissolves.
    expect(detail.exercises.map((e) => e.supersetGroup), [0, 0, null]);
    final set = detail.exercises.first.sets.last;
    expect((set.type, set.rpe, set.isCompleted), (SetType.failure, 10, true));

    final records = await env.container
        .read(exerciseInsightsRepositoryProvider)
        .currentRecords(bench.id);
    expect(
      records.firstWhere((r) => r.kind == RecordKind.heaviestWeight).value,
      110,
    );
  });

  test('a second import of the same file changes nothing', () async {
    await import(session);
    final before = await dump();
    final revision = env.historyRevision;
    final again = await import(session);
    expect((again.workouts, again.duplicates), (0, 1));
    expect(again.newExercises, isEmpty);
    expect(await dump(), before);
    expect(env.historyRevision, revision);
  });

  test('a newer export adds only new workouts', () async {
    await import(session);
    // The user edits the imported workout in this app.
    final detail = (await stored()).single;
    await env.workouts.saveEdited(
      detail.copyWith(workout: detail.workout.copyWith(title: 'My title')),
    );
    final result = await import([...session, later]);
    expect((result.workouts, result.duplicates), (1, 1));
    expect((await stored()).map((d) => d.workout.title), ['Later', 'My title']);
  });

  test('a workout with a new title in Hevy is no new workout', () async {
    await import(session);
    final result = await import([
      hevyRow(title: 'Renamed', exercise: 'Bench Press (Barbell)', reps: 5),
      later,
    ]);
    expect((result.workouts, result.duplicates), (1, 1));
  });

  test('two workouts of the same minute both arrive', () async {
    final rows = [
      hevyRow(title: 'A', reps: 5, kg: 5),
      hevyRow(title: 'B', reps: 5, kg: 5),
    ];
    expect((await import(rows)).workouts, 2);
    expect((await import(rows)).duplicates, 2);
  });

  test('a later import reuses a renamed custom exercise', () async {
    await import(session);
    final created = (await env.exercises.watchAll().first).firstWhere(
      (e) => e.name == 'Zercher Squat',
    );
    expect(
      (created.isCustom, created.primaryMuscle),
      (true, Muscle.quadriceps),
    );
    await env.exercises.updateCustom(
      created.id,
      ExerciseDraft.fromExercise(created).copyWith(name: 'Zerchers'),
    );
    final result = await import([
      hevyRow(
        start: '1 Apr 2025, 10:00',
        exercise: 'Zercher Squat',
        kg: 70,
        reps: 5,
      ),
    ]);
    expect(result.newExercises, isEmpty);
    expect((await stored()).first.exercises.single.exercise.id, created.id);
  });

  test('values that a type cannot show go to the notes', () async {
    final preview = await import([
      hevyRow(
        exercise: 'Farmers Walk',
        notes: 'Straps',
        kg: 40,
        km: 0.05,
        seconds: 45,
        rpe: 8,
      ),
    ]);
    expect(preview.setsWithNotes, 1);
    final item = (await stored()).single.exercises.single;
    expect(item.exercise.type, ExerciseType.weightDistance);
    expect(
      item.sets.single.values,
      const SetValues(weightKg: 40, distanceM: 50),
    );
    expect(item.notes, 'Straps\nSet 1: 0:45, RPE 8');
  });

  test('a workout in progress blocks the import', () async {
    await env.active.startEmpty();
    final before = await dump();
    await expectLater(import(session), throwsA(isA<ImportException>()));
    expect(await dump(), before);
  });

  test('an error rolls everything back', () async {
    // A block with this ID exists already, so the last insert fails.
    final own = await env.logWorkout([
      makeItem(bench, [makeSet(kg: 90, reps: 5)]),
    ]);
    final file = (await service().previewHevy(hevyCsv(session))).file;
    await env.db.customStatement(
      'INSERT INTO workout_exercises (id, workout_id, exercise_id, position) '
      "VALUES ('${file.workouts.single.id}_0', '$own', '${bench.id}', 1)",
    );
    final before = await dump();
    await expectLater(service().importFile(file), throwsA(anything));
    expect(await dump(), before);
  });

  test('imports 1,000 workouts with 20,000 sets', () async {
    final rows = [
      for (var w = 0; w < 1000; w++)
        for (var e = 0; e < 5; e++)
          for (var s = 0; s < 4; s++)
            hevyRow(
              start:
                  '${w % 28 + 1} ${const ['Jan', 'Feb', 'Mar', 'Apr'][w ~/ 28 % 4]} '
                  '${2010 + w ~/ 112}, 17:29',
              end: '',
              exercise:
                  [
                    'Bench Press (Barbell)',
                    'Squat (Barbell)',
                    'Pull Up',
                    'Plank',
                    'Zercher Squat',
                  ][e],
              index: s,
              kg: e == 2 || e == 3 ? '' : 40 + w % 50,
              reps: e == 3 ? '' : 5 + s,
              seconds: e == 3 ? 60 : '',
            ),
    ];
    final watch = Stopwatch()..start();
    final result = await import(rows);
    watch.stop();
    // ignore: avoid_print
    print('Imported in ${watch.elapsedMilliseconds} ms');
    expect((result.workouts, result.sets), (1000, 20000));
    expect(await env.workouts.count(), 1000);
    final sets = await env.db.select(env.db.workoutSets).get();
    expect(sets, hasLength(20000));
    // Generous, because other work can slow the machine down.
    expect(watch.elapsed, lessThan(const Duration(seconds: 30)));
  });
}
