import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;

import '../../domain/models/enums.dart';
import 'tables.dart';

export 'tables.dart' show statusActive, statusCompleted;

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Exercises,
    ExerciseMuscles,
    RoutineFolders,
    Routines,
    RoutineExercises,
    RoutineSets,
    Workouts,
    WorkoutExercises,
    WorkoutSets,
    RestTimers,
    PersonalRecords,
    Measurements,
    MeasurementValues,
    Settings,
  ],
  views: [CompletedSets],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens the app database on a background isolate.
  factory AppDatabase.open() => AppDatabase(
    driftDatabase(
      name: 'yakada',
      native: const DriftNativeOptions(setup: _configure),
    ),
  );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );
}

/// Runs on the database isolate, so it must stay a top-level function.
void _configure(CommonDatabase db) {
  db.execute('PRAGMA journal_mode = WAL');
  db.execute('PRAGMA synchronous = NORMAL');
  // The workout notification can open a second connection.
  db.execute('PRAGMA busy_timeout = 5000');
}
