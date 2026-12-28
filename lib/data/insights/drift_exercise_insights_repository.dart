import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../domain/domain.dart';
import '../db/database.dart';
import '../repositories/mappers.dart';

/// Reads the `completed_sets` view, so an active workout never shows up here.
class DriftExerciseInsightsRepository implements ExerciseInsightsRepository {
  DriftExerciseInsightsRepository(this.db, {required this.includeWarmups});

  final AppDatabase db;
  final bool includeWarmups;

  /// Restricts aggregates to the sets that count. History ignores this filter.
  String get _counted =>
      includeWarmups ? '' : "AND completed_sets.type <> 'warmup'";

  // Includes every session with the timestamp of the last one. The cursor
  // holds a time only, so a cut between equal timestamps would lose sessions.
  static String sessionsSql({required bool hasCursor}) {
    final cursor = hasCursor ? 'AND started_at < ?3' : '';
    return '''
      SELECT set_id FROM completed_sets
      WHERE exercise_id = ?1 $cursor AND started_at >= (
        SELECT MIN(started_at) FROM (
          SELECT DISTINCT workout_id, started_at FROM completed_sets
          WHERE exercise_id = ?1 $cursor
          ORDER BY started_at DESC LIMIT ?2
        )
      )
    ''';
  }

  /// A page can exceed [limit] when several sessions start at the same time.
  @override
  Future<List<ExerciseSession>> history(
    String exerciseId, {
    DateTime? before,
    int limit = 20,
  }) async {
    final rows =
        await db
            .customSelect(
              '''
              SELECT s.*, w.id AS session_id, w.title AS session_title,
                w.started_at AS session_start, w.body_weight_kg AS body_weight
              FROM (${sessionsSql(hasCursor: before != null)}) c
              JOIN workout_sets s ON s.id = c.set_id
              JOIN workout_exercises we ON we.id = s.workout_exercise_id
              JOIN workouts w ON w.id = we.workout_id
              ORDER BY w.started_at DESC, w.id DESC, we.position, s.position
              ''',
              variables: [
                Variable.withString(exerciseId),
                Variable.withInt(limit),
                if (before != null) Variable.withInt(toMillis(before)),
              ],
            )
            .get();
    final sessions = rows.groupListsBy((r) => r.read<String>('session_id'));
    return [
      for (final MapEntry(key: id, value: sets) in sessions.entries)
        ExerciseSession(
          workoutId: id,
          title: sets.first.read<String>('session_title'),
          startedAt: fromMillis(sets.first.read<int>('session_start')),
          bodyWeightKg: sets.first.readNullable<double>('body_weight'),
          sets: [
            for (final row in sets)
              workoutSetFromRow(db.workoutSets.map(row.data)),
          ],
        ),
    ];
  }

  static String _aggregate(ExerciseMetric metric) => switch (metric) {
    ExerciseMetric.heaviestWeight => 'MAX(weight_kg)',
    ExerciseMetric.bestE1rm => 'MAX(e1rm_kg)',
    ExerciseMetric.bestSetVolume => 'MAX(volume_kg)',
    ExerciseMetric.sessionVolume => 'SUM(volume_kg)',
    ExerciseMetric.mostReps => 'MAX(reps)',
    ExerciseMetric.totalReps => 'SUM(reps)',
    ExerciseMetric.longestDuration => 'MAX(duration_s)',
    ExerciseMetric.totalDuration => 'SUM(duration_s)',
    ExerciseMetric.longestDistance => 'MAX(distance_m)',
    ExerciseMetric.totalDistance => 'SUM(distance_m)',
    ExerciseMetric.bestPace =>
      'MIN(CASE WHEN distance_m > 0 AND duration_s > 0 '
          'THEN duration_s * 1000.0 / distance_m END)',
  };

  @override
  Future<List<ChartPoint>> series(
    String exerciseId,
    ExerciseMetric metric, {
    int? fromDay,
  }) => _points(
    '''
    SELECT workout_id, started_at, CAST(${_aggregate(metric)} AS REAL) AS value
    FROM completed_sets
    WHERE exercise_id = ? $_counted ${fromDay == null ? '' : 'AND day >= ?'}
    GROUP BY workout_id HAVING value IS NOT NULL
    ORDER BY started_at, workout_id
    ''',
    [
      Variable.withString(exerciseId),
      if (fromDay != null) Variable.withInt(fromDay),
    ],
  );

  @override
  Future<List<ChartPoint>> routineVolume(
    String routineId, {
    int limit = 20,
  }) async {
    final newestFirst = await _points(
      '''
      SELECT workout_id, started_at, CAST(SUM(volume_kg) AS REAL) AS value
      FROM completed_sets
      WHERE routine_id = ? $_counted
      GROUP BY workout_id HAVING value IS NOT NULL
      ORDER BY started_at DESC, workout_id DESC LIMIT ?
      ''',
      [Variable.withString(routineId), Variable.withInt(limit)],
    );
    return newestFirst.reversed.toList();
  }

  Future<List<ChartPoint>> _points(String sql, List<Variable> variables) async {
    final rows = await db.customSelect(sql, variables: variables).get();
    return [
      for (final row in rows)
        ChartPoint(
          date: fromMillis(row.read<int>('started_at')),
          value: row.read<double>('value'),
          workoutId: row.read<String>('workout_id'),
        ),
    ];
  }

  @override
  Future<List<PersonalRecord>> currentRecords(String exerciseId) async {
    final rows =
        await db
            .customSelect(
              '''
              SELECT r.* FROM personal_records r
              JOIN (
                SELECT kind, MAX(value) AS best FROM personal_records
                WHERE exercise_id = ?1 GROUP BY kind
              ) b ON b.kind = r.kind AND b.best = r.value
              WHERE r.exercise_id = ?1
              ''',
              variables: [Variable.withString(exerciseId)],
            )
            .get();
    return [
      for (final row in rows) recordFromRow(db.personalRecords.map(row.data)),
    ]..sort((a, b) => a.kind.index.compareTo(b.kind.index));
  }

  /// Heaviest weight per rep count, with the first date that reached it. Empty
  /// for assisted exercises, where more weight means less work.
  @override
  Future<List<({int reps, double weightKg, DateTime date, String workoutId})>>
  bestWeightByReps(String exerciseId) async {
    final rows =
        await db
            .customSelect(
              '''
              SELECT * FROM (
                SELECT reps, weight_kg, started_at, workout_id,
                  ROW_NUMBER() OVER (
                    PARTITION BY reps
                    ORDER BY weight_kg DESC, started_at, workout_id
                  ) AS rank
                FROM completed_sets JOIN exercises e ON e.id = exercise_id
                WHERE exercise_id = ? AND reps > 0 AND weight_kg IS NOT NULL
                  AND e.type IN ('weightReps', 'weightedBodyweight') $_counted
              ) WHERE rank = 1 ORDER BY reps
              ''',
              variables: [Variable.withString(exerciseId)],
            )
            .get();
    return [
      for (final row in rows)
        (
          reps: row.read<int>('reps'),
          weightKg: row.read<double>('weight_kg'),
          date: fromMillis(row.read<int>('started_at')),
          workoutId: row.read<String>('workout_id'),
        ),
    ];
  }
}
