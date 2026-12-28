import 'package:drift/drift.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/domain/domain.dart';

import 'fixtures.dart';

/// Inserts [workouts] completed workouts with five exercises of four sets each,
/// one every second day, ending at [newest]. IDs are `big_w0` (oldest) and up.
///
/// Derived columns stay empty. Run `recomputeAll` if a test needs them.
Future<void> insertBigHistory(
  AppDatabase db, {
  int workouts = 1500,
  DateTime? newest,
}) async {
  final end = newest ?? fixtureNow;
  const exercises = [bench, squat, pushUp, pullUp, plank];
  await db.batch((batch) {
    for (var w = 0; w < workouts; w++) {
      final start = DateTime(
        end.year,
        end.month,
        end.day - (workouts - 1 - w) * 2,
        end.hour,
      );
      batch.insert(
        db.workouts,
        WorkoutsCompanion.insert(
          id: 'big_w$w',
          status: statusCompleted,
          title: 'Workout $w',
          startedAt: start.millisecondsSinceEpoch,
          day: epochDayOf(start),
          durationS: Value(3000 + w % 600),
        ),
      );
      for (final (e, exercise) in exercises.indexed) {
        final itemId = 'big_w${w}_e$e';
        batch.insert(
          db.workoutExercises,
          WorkoutExercisesCompanion.insert(
            id: itemId,
            workoutId: 'big_w$w',
            exerciseId: exercise.id,
            position: e,
          ),
        );
        final fields = exercise.type.fields;
        batch.insertAll(db.workoutSets, [
          for (var s = 0; s < 4; s++)
            WorkoutSetsCompanion.insert(
              id: '${itemId}_s$s',
              workoutExerciseId: itemId,
              position: s,
              type: s == 0 ? SetType.warmup : SetType.normal,
              weightKg: Value(
                fields.contains(SetField.weight) ? 40 + w % 50 + s * 2.5 : null,
              ),
              reps: Value(fields.contains(SetField.reps) ? 5 + w % 8 : null),
              durationS: Value(
                fields.contains(SetField.duration) ? 30 + w % 90 : null,
              ),
              isCompleted: const Value(true),
              completedAt: Value(start.millisecondsSinceEpoch + s * 180000),
            ),
        ]);
      }
    }
  });
}
