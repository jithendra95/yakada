import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/data/seed/seed_service.dart';
import 'package:yakada/domain/domain.dart';

import 'fakes.dart';
import 'fixtures.dart';

AppDatabase openMemoryDatabase() => AppDatabase(
  // Synchronous closing keeps widget tests free of pending timers.
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// Serialises exercises in the format of `exercises.json`.
String seedJson(List<Exercise> exercises, {int version = 1}) => jsonEncode({
  'version': version,
  'exercises': [
    for (final e in exercises)
      {
        'id': e.id,
        'name': e.name,
        'equipment': e.equipment.name,
        'type': e.type.name,
        'bw': e.usesBodyWeight,
        'primary': e.primaryMuscle.name,
        'secondary': [for (final m in e.secondaryMuscles) m.name],
        'steps': e.instructions,
      },
  ],
});

const starterJson = '''
{"version":1,"routines":[{"id":"st_push","name":"Push","notes":"Rest well.",
"exercises":[
 {"exerciseId":"ex_barbell_bench_press","restSeconds":120,"superset":null,
  "sets":[{"type":"warmup","repsMin":10,"repsMax":10},
          {"type":"normal","repsMin":6,"repsMax":8}]},
 {"exerciseId":"ex_plank","restSeconds":null,"superset":null,
  "sets":[{"type":"normal","durationS":45}]}]}]}
''';

/// The real provider graph on an in-memory database with fixture exercises, a
/// movable clock, and fake notifications.
class TestEnv {
  TestEnv._(this.db, this.container, this.notifications, this._now);

  static Future<TestEnv> create({
    AppSettings settings = const AppSettings(),
    AppDatabase? database,
    List<Override> overrides = const [],
  }) async {
    final db = database ?? openMemoryDatabase();
    final notifications = FakeNotificationService();
    final now = [fixtureNow];
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now.first),
        notificationServiceProvider.overrideWithValue(notifications),
        settingsProvider.overrideWith(() => SettingsNotifier(settings)),
        assetLoaderProvider.overrideWithValue(
          (asset) async =>
              asset == exercisesAsset
                  ? seedJson(fixtureExercises)
                  : starterJson,
        ),
        ...overrides,
      ],
    );
    await container.read(seedServiceProvider).ensureSeeded();
    await container.read(settingsRepositoryProvider).save(settings);
    return TestEnv._(db, container, notifications, now);
  }

  final AppDatabase db;
  final ProviderContainer container;
  final FakeNotificationService notifications;
  final List<DateTime> _now;

  DateTime get now => _now.first;
  set now(DateTime value) => _now.first = value;
  void advance(Duration by) => now = now.add(by);

  ExerciseRepository get exercises =>
      container.read(exerciseRepositoryProvider);
  RoutineRepository get routines => container.read(routineRepositoryProvider);
  ActiveWorkoutRepository get active =>
      container.read(activeWorkoutRepositoryProvider);
  WorkoutRepository get workouts => container.read(workoutRepositoryProvider);
  MeasurementRepository get measurements =>
      container.read(measurementRepositoryProvider);
  int get historyRevision => container.read(historyRevisionProvider);

  /// Logs and finishes a workout through the public API. Returns its ID.
  Future<String> logWorkout(
    List<WorkoutExercise> items, {
    DateTime? startedAt,
    String? routineId,
    String title = 'Workout',
    int durationS = 3600,
  }) async {
    if (routineId == null) {
      await active.startEmpty();
    } else {
      await active.startFromRoutine(routineId);
      final copy = (await active.load())!;
      await active.deleteExercises([for (final e in copy.exercises) e.id]);
    }
    final placed = [
      for (final (i, e) in items.indexed)
        e.copyWith(
          position: i,
          sets: [for (final (j, s) in e.sets.indexed) s.copyWith(position: j)],
        ),
    ];
    await active.upsertExercises(placed);
    await active.upsertSets({for (final e in placed) e.id: e.sets});
    return active.finish(
      FinishInput(
        title: title,
        startedAt: startedAt ?? now,
        durationS: durationS,
      ),
    );
  }

  Future<void> dispose() async {
    container.dispose();
    await db.close();
  }
}

/// Creates an environment and disposes it after the test.
Future<TestEnv> createEnv({AppSettings settings = const AppSettings()}) async {
  final env = await TestEnv.create(settings: settings);
  addTearDown(env.dispose);
  return env;
}
