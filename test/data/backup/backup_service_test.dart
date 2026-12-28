import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/backup/backup_format.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/big_history.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

typedef Json = Map<String, dynamic>;

Future<Map<String, List<Map<String, Object?>>>> dump(AppDatabase db) async => {
  for (final t in db.allTables)
    t.actualTableName: [
      for (final row
          in await db
              .customSelect(
                'SELECT * FROM "${t.actualTableName}" ORDER BY rowid',
              )
              .get())
        row.data,
    ],
};

/// The columns or rows of one table in a decoded backup.
List<Object?> part(Json root, String table, String key) =>
    ((root['tables'] as Json)[table] as Json)[key] as List<Object?>;

/// Fills every table that a backup can hold.
Future<TestEnv> filledEnv() async {
  final env = await createEnv(
    settings: const AppSettings(
      weightUnit: WeightUnit.lb,
      theme: ThemePreference.dark,
    ),
  );
  final folder = await env.routines.createFolder('Strength');
  final routineId = await env.routines.save(
    makeRoutine({bench: 3, squat: 2}, folderId: folder),
  );
  await env.exercises.setPinnedNote(bench.id, 'Elbows in — "tight" 💪');
  await env.exercises.createCustom(
    const ExerciseDraft(
      name: 'My lift',
      equipment: Equipment.other,
      type: ExerciseType.weightReps,
      primaryMuscle: Muscle.chest,
    ),
  );
  await env.measurements.save(
    MeasurementEntry(
      day: epochDayOf(DateTime(2025, 5, 1)),
      values: const {BodyMetric.bodyWeight: 80.123456789, BodyMetric.neck: 0.4},
      note: 'Line one\nline two',
    ),
  );
  await env.logWorkout(
    [
      makeItem(bench, [
        makeSet(kg: 60, reps: 5),
        makeSet(kg: 61.23497, reps: 5),
      ]),
    ],
    startedAt: DateTime(2025, 5, 20, 9),
    routineId: routineId,
  );
  await env.logWorkout([
    makeItem(bench, [makeSet(kg: 70, reps: 5)]),
    makeItem(pullUp, [makeSet(reps: 8)]),
  ]);
  return env;
}

void main() {
  BackupService service(TestEnv env) =>
      env.container.read(backupServiceProvider);
  Matcher rejects([String? text]) => throwsA(
    isA<BackupException>().having(
      (e) => e.message,
      'message',
      contains(text ?? 'damaged'),
    ),
  );

  test('export, delete all, restore gives identical rows', () async {
    final env = await filledEnv();
    final before = await dump(env.db);
    for (final table in before.keys.where((t) => t != 'rest_timers')) {
      expect(before[table], isNotEmpty, reason: table);
    }
    final json = await service(env).exportJson();

    await service(env).deleteAllData();
    expect(await env.workouts.count(), 0);
    expect(await env.routines.watchRoutines().first, isEmpty);
    expect(await env.measurements.watchAll().first, isEmpty);
    expect(await env.exercises.watchAll().first, hasLength(10));
    expect(env.container.read(settingsProvider), const AppSettings());

    final revision = env.historyRevision;
    await service(env).restoreJson(json);
    expect(await dump(env.db), before);
    expect(env.historyRevision, greaterThan(revision));
    expect(env.container.read(settingsProvider).weightUnit, WeightUnit.lb);
  });

  test('restores a backup from before the rename', () async {
    final env = await filledEnv();
    final before = await dump(env.db);
    final root = jsonDecode(await service(env).exportJson()) as Json;
    expect(root['app'], 'yakada');
    root['app'] = 'my_workout';

    await service(env).deleteAllData();
    await service(env).restoreJson(jsonEncode(root));

    expect(await dump(env.db), before);
  });

  test('open screens see restored data', () async {
    final env = await filledEnv();
    final json = await service(env).exportJson();
    await service(env).deleteAllData();
    final names = <int>[];
    final sub = env.routines.watchRoutines().listen((r) => names.add(r.length));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await service(env).restoreJson(json);
    await pumpEventQueue();
    expect(names.first, 0);
    expect(names.last, 1);
  });

  test('the workout in progress stays out of the file', () async {
    final env = await filledEnv();
    final workoutId = await env.active.startEmpty();
    final item = makeItem(bench, [makeSet(kg: 50, reps: 5)]);
    await env.active.upsertExercises([item]);
    await env.active.upsertSets({item.id: item.sets});
    await env.active.saveRestTimer(
      RestTimerState(
        workoutId: workoutId,
        workoutExerciseId: item.id,
        endsAt: env.now,
        totalSeconds: 60,
      ),
    );
    final json = await service(env).exportJson();
    expect(json, isNot(contains(workoutId)));
    expect(json, isNot(contains(item.id)));
    await env.active.discard();
    await service(env).restoreJson(json);
    expect(await env.workouts.count(), 2);
    expect(await env.active.load(), isNull);
  });

  test('restore and delete wait for the workout in progress', () async {
    final env = await filledEnv();
    final json = await service(env).exportJson();
    await env.active.startEmpty();
    final before = await dump(env.db);
    await expectLater(service(env).restoreJson(json), rejects('in progress'));
    await expectLater(service(env).deleteAllData(), rejects('in progress'));
    expect(await dump(env.db), before);
  });

  test('restore adds built-in exercises that the backup lacks', () async {
    final env = await createEnv();
    final root = jsonDecode(await service(env).exportJson()) as Json;
    for (final name in ['exercises', 'exercise_muscles', 'settings']) {
      part(root, name, 'rows').clear();
    }
    await service(env).restoreJson(jsonEncode(root));
    expect(await env.exercises.watchAll().first, hasLength(10));
  });

  group('a rejected file leaves the data alone', () {
    late TestEnv env;
    late Map<String, List<Map<String, Object?>>> before;
    late Json root;

    setUp(() async {
      env = await filledEnv();
      before = await dump(env.db);
      root = jsonDecode(await service(env).exportJson()) as Json;
    });

    Future<void> expectRejected([String? text, String? json]) async {
      await expectLater(
        service(env).restoreJson(json ?? jsonEncode(root)),
        rejects(text),
      );
      expect(await dump(env.db), before);
    }

    void setCell(String table, String column, Object? value, {int row = 0}) {
      final cells = part(root, table, 'rows')[row] as List<Object?>;
      cells[part(root, table, 'columns').indexOf(column)] = value;
    }

    test('text, other JSON, and cut files', () async {
      final json = jsonEncode(root);
      for (final bad in [
        '',
        'hello',
        '[]',
        '{"app":"other"}',
        json.substring(0, json.length ~/ 2),
      ]) {
        await expectRejected('not a Yakada backup', bad);
      }
    });

    test('a newer schema or format', () async {
      root['schemaVersion'] = env.db.schemaVersion + 1;
      await expectRejected('newer version');
      root['schemaVersion'] = env.db.schemaVersion;
      root['format'] = backupFormat + 1;
      await expectRejected('newer version');
    });

    test('a missing or unknown table', () async {
      final tables = root['tables'] as Json;
      final sets = tables.remove('workout_sets');
      await expectRejected();
      tables['workout_sets'] = sets;
      tables['passwords'] = {'columns': <String>[], 'rows': <Object?>[]};
      await expectRejected();
    });

    test('a missing column and a short row', () async {
      (part(root, 'workouts', 'rows').first as List<Object?>).removeLast();
      await expectRejected();
      final columns = part(root, 'routines', 'columns');
      final name = columns.indexOf('name');
      columns.removeAt(name);
      for (final row in part(root, 'routines', 'rows')) {
        (row as List<Object?>).removeAt(name);
      }
      await expectRejected();
    });

    for (final (table, column, value) in [
      ('workouts', 'title', null),
      ('workouts', 'started_at', 'yesterday'),
      ('workouts', 'started_at', 9e18.toInt()),
      ('workouts', 'day', 1 << 50),
      ('workouts', 'status', 'paused'),
      ('workouts', 'routine_id', 'gone'),
      ('workout_sets', 'type', 'giant'),
      ('workout_sets', 'reps', 2.5),
      ('workout_sets', 'weight_kg', -5),
      ('workout_sets', 'is_completed', 2),
      ('workout_sets', 'workout_exercise_id', 'gone'),
      ('measurement_values', 'metric', 'wingspan'),
      ('exercises', 'instructions', '{"a":1}'),
      ('exercises', 'id', 'renamed'),
    ]) {
      test('$table.$column = $value', () async {
        setCell(table, column, value);
        await expectRejected();
      });
    }

    test('a seed version that would break the next start', () async {
      for (final row in part(root, 'settings', 'rows').cast<List<Object?>>()) {
        if (row[0] == 'seed_version') row[1] = '"x"';
      }
      await expectRejected();
    });

    test('duplicate keys', () async {
      final rows = part(root, 'workouts', 'rows');
      rows.add([...rows.first as List<Object?>]);
      await expectRejected();
    });

    test('an error while writing rolls back', () async {
      await env.db.customStatement(
        'CREATE TRIGGER fail BEFORE INSERT ON personal_records '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await expectRejected('unchanged');
    });
  });

  test('the summary counts the content', () async {
    final env = await filledEnv();
    final file = await decodeBackup(
      await service(env).exportJson(),
      schemaVersion: env.db.schemaVersion,
    );
    expect(file.summary.workouts, 2);
    expect(file.summary.routines, 1);
    expect(file.summary.measurements, 1);
    expect(file.summary.exportedAt, isNotNull);
  });

  test('1,500 workouts survive a round trip', () async {
    final env = await createEnv();
    await insertBigHistory(env.db);
    final watch = Stopwatch()..start();
    final json = await service(env).exportJson();
    final exported = watch.elapsedMilliseconds;
    await service(env).restoreJson(json);
    printOnFailure(
      'export $exported ms, total ${watch.elapsedMilliseconds} ms',
    );
    expect(await env.workouts.count(), 1500);
    expect(json.length, lessThan(12 * 1000 * 1000));
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });
}
