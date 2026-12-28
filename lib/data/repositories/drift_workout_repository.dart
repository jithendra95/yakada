import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../core/epoch_day.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import 'mappers.dart';

class DriftWorkoutRepository implements WorkoutRepository {
  DriftWorkoutRepository(
    this._db, {
    required DerivedDataService derived,
    required void Function() onHistoryChanged,
  }) : _derived = derived,
       _onHistoryChanged = onHistoryChanged;

  static const _previewLength = 4;

  final AppDatabase _db;
  final DerivedDataService _derived;
  final void Function() _onHistoryChanged;

  @override
  Future<List<WorkoutSummary>> page({
    ({DateTime startedAt, String id})? before,
    int limit = 30,
  }) async {
    final rows =
        await _db
            .customSelect(
              pageSql(hasCursor: before != null),
              variables: [
                if (before != null) ...[
                  Variable.withInt(toMillis(before.startedAt)),
                  Variable.withString(before.id),
                ],
                Variable.withInt(limit),
              ],
            )
            .get();
    return _summaries([for (final r in rows) _db.workouts.map(r.data)]);
  }

  /// Public so a test can check the query plan.
  static String pageSql({required bool hasCursor}) => '''
    SELECT * FROM workouts WHERE status = 'completed'
    ${hasCursor ? 'AND (started_at, id) < (?, ?)' : ''}
    ORDER BY started_at DESC, id DESC LIMIT ?
  ''';

  @override
  Future<List<WorkoutSummary>> onDay(int day) async => _summaries(
    await (_db.select(_db.workouts)
          ..where((t) => t.day.equals(day) & t.status.equals(statusCompleted))
          ..orderBy([
            (t) => OrderingTerm.asc(t.startedAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get(),
  );

  Future<List<WorkoutSummary>> _summaries(List<WorkoutRow> workouts) async {
    if (workouts.isEmpty) return const [];
    final marks = List.filled(workouts.length, '?').join(', ');
    final rows =
        await _db
            .customSelect(
              '''
              SELECT we.workout_id, we.exercise_id, e.name, COUNT(s.id) AS sets
              FROM workout_exercises we
              JOIN exercises e ON e.id = we.exercise_id
              LEFT JOIN workout_sets s
                ON s.workout_exercise_id = we.id AND s.is_completed = 1
              WHERE we.workout_id IN ($marks)
              GROUP BY we.id
              ORDER BY we.workout_id, we.position, we.id
              ''',
              variables: [for (final w in workouts) Variable.withString(w.id)],
            )
            .get();
    final byWorkout = rows.groupListsBy((r) => r.read<String>('workout_id'));
    return [
      for (final workout in workouts)
        WorkoutSummary(
          workout: workoutFromRow(workout),
          exerciseCount: byWorkout[workout.id]?.length ?? 0,
          preview: [
            for (final row
                in byWorkout[workout.id]?.take(_previewLength) ??
                    const <QueryRow>[])
              (
                exerciseId: row.read<String>('exercise_id'),
                name: row.read<String>('name'),
                sets: row.read<int>('sets'),
              ),
          ],
        ),
    ];
  }

  @override
  Future<WorkoutDetail?> getDetail(String id) => _db.transaction(() async {
    final row = await _completed(id);
    if (row == null) return null;
    final records =
        await (_db.select(_db.personalRecords)
          ..where((t) => t.workoutId.equals(id))).get();
    return WorkoutDetail(
      workout: workoutFromRow(row),
      exercises: await loadWorkoutExercises(_db, id),
      records: records.map(recordFromRow).toList(),
    );
  });

  Future<WorkoutRow?> _completed(String id) =>
      (_db.select(_db.workouts)..where(
        (t) => t.id.equals(id) & t.status.equals(statusCompleted),
      )).getSingleOrNull();

  Future<Set<String>> _exerciseIds(String workoutId) async => {
    for (final row
        in await (_db.select(_db.workoutExercises)
          ..where((t) => t.workoutId.equals(workoutId))).get())
      row.exerciseId,
  };

  @override
  Future<void> saveEdited(WorkoutDetail detail) async {
    final workout = detail.workout;
    await _db.transaction(() async {
      if (await _completed(workout.id) == null) {
        throw StateError('Workout ${workout.id} is not a completed workout.');
      }
      final before = await _exerciseIds(workout.id);
      await (_db.update(_db.workouts)
        ..where((t) => t.id.equals(workout.id))).write(
        WorkoutsCompanion(
          title: Value(workout.title),
          notes: Value(workout.notes),
          startedAt: Value(toMillis(workout.startedAt)),
          day: Value(epochDayOf(workout.startedAt)),
          durationS: Value(workout.durationS),
          photoPath: Value(workout.photoPath),
        ),
      );
      await (_db.delete(_db.workoutExercises)
        ..where((t) => t.workoutId.equals(workout.id))).go();
      await _db.batch((batch) {
        for (final (i, exercise)
            in normaliseSupersets(detail.exercises).indexed) {
          batch.insert(
            _db.workoutExercises,
            workoutExerciseToRow(exercise.copyWith(position: i), workout.id),
          );
          batch.insertAll(_db.workoutSets, [
            for (final (j, set) in exercise.sets.indexed)
              workoutSetToRow(set.copyWith(position: j), exercise.id),
          ]);
        }
      });
      await _derived.recomputeWorkouts({workout.id});
      final after = {for (final e in detail.exercises) e.exercise.id};
      await _derived.recomputeExercises(before.difference(after));
    });
    _onHistoryChanged();
  }

  @override
  Future<void> delete(String id) async {
    await _db.transaction(() async {
      if (await _completed(id) == null) return;
      final exercises = await _exerciseIds(id);
      await (_db.delete(_db.workouts)..where((t) => t.id.equals(id))).go();
      await _derived.recomputeExercises(exercises);
    });
    _onHistoryChanged();
  }

  @override
  Future<int> count() async {
    final row =
        await _db
            .customSelect(
              "SELECT COUNT(*) AS n FROM workouts WHERE status = 'completed'",
            )
            .getSingle();
    return row.read<int>('n');
  }

  @override
  Future<Set<int>> trainedDays({int? fromDay, int? toDay}) async {
    final rows =
        await _db
            .customSelect(
              '''
              SELECT DISTINCT day FROM workouts
              WHERE status = 'completed'
              ${fromDay == null ? '' : 'AND day >= ?'}
              ${toDay == null ? '' : 'AND day <= ?'}
              ''',
              variables: [
                if (fromDay != null) Variable.withInt(fromDay),
                if (toDay != null) Variable.withInt(toDay),
              ],
            )
            .get();
    return {for (final row in rows) row.read<int>('day')};
  }
}
