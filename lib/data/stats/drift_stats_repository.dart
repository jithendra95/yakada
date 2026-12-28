import 'package:drift/drift.dart';

import '../../domain/domain.dart';
import '../db/database.dart';
import '../repositories/mappers.dart';
import 'stats_buckets.dart';

/// Reads completed workouts only. Series have no gaps: a bucket without
/// training has zero totals. An open end runs to the first or last trained day.
class DriftStatsRepository implements StatsRepository {
  DriftStatsRepository(
    this.db, {
    required this.includeWarmups,
    required this.firstWeekday,
  });

  final AppDatabase db;
  final bool includeWarmups;
  final int firstWeekday;

  @override
  Future<PeriodTotals> totals({int? fromDay, int? toDay}) async =>
      (await _dailyTotals(
        fromDay,
        toDay,
      )).values.fold<PeriodTotals>(const PeriodTotals(), _add);

  @override
  Future<List<({int bucketStart, PeriodTotals totals})>> series(
    StatsBucket b, {
    int? fromDay,
    int? toDay,
  }) async {
    final daily = await _dailyTotals(fromDay, toDay);
    final buckets = _emptyBuckets(
      b,
      daily.keys,
      () => const PeriodTotals(),
      fromDay: fromDay,
      toDay: toDay,
    );
    for (final MapEntry(key: day, value: totals) in daily.entries) {
      buckets.update(_bucketOf(b, day), (sum) => _add(sum, totals));
    }
    return [
      for (final e in buckets.entries) (bucketStart: e.key, totals: e.value),
    ];
  }

  @override
  Future<Map<Muscle, double>> setsPerMuscle({int? fromDay, int? toDay}) async {
    final rows = await _select(
      setsPerExerciseSql(
        hasFrom: fromDay != null,
        hasTo: toDay != null,
        includeWarmups: includeWarmups,
      ),
      fromDay,
      toDay,
    );
    return muscleSetCounts(await _withExercises(rows));
  }

  @override
  Future<List<({int bucketStart, Map<Muscle, double> sets})>> muscleSeries(
    StatsBucket b, {
    int? fromDay,
  }) async {
    final rows = await _select(
      '''
      SELECT day, exercise_id, COUNT(*) AS sets
      FROM ${_setsIn(hasFrom: fromDay != null)}
      $_typeFilter
      GROUP BY day, exercise_id
      ''',
      fromDay,
      null,
    );
    final exercises = await loadExercises(
      db,
      rows.map((r) => r.read<String>('exercise_id')),
    );
    final buckets = _emptyBuckets(
      b,
      rows.map((r) => r.read<int>('day')),
      () => <({Exercise exercise, int sets})>[],
      fromDay: fromDay,
    );
    for (final row in rows) {
      buckets[_bucketOf(b, row.read<int>('day'))]!.add((
        exercise: exercises[row.read<String>('exercise_id')]!,
        sets: row.read<int>('sets'),
      ));
    }
    return [
      for (final e in buckets.entries)
        (bucketStart: e.key, sets: muscleSetCounts(e.value)),
    ];
  }

  @override
  Future<List<({Exercise exercise, int workouts, int sets})>> topExercises({
    int? fromDay,
    int limit = 20,
  }) async {
    final rows =
        await db
            .customSelect(
              '''
              SELECT exercise_id, COUNT(DISTINCT workout_id) AS workouts,
                COUNT(*) AS sets
              FROM ${_setsIn(hasFrom: fromDay != null)}
              $_typeFilter
              GROUP BY exercise_id
              ORDER BY workouts DESC, sets DESC, exercise_id
              LIMIT ?
              ''',
              variables: [
                if (fromDay != null) Variable.withInt(fromDay),
                Variable.withInt(limit),
              ],
            )
            .get();
    final exercises = await loadExercises(
      db,
      rows.map((r) => r.read<String>('exercise_id')),
    );
    return [
      for (final row in rows)
        (
          exercise: exercises[row.read<String>('exercise_id')]!,
          workouts: row.read<int>('workouts'),
          sets: row.read<int>('sets'),
        ),
    ];
  }

  String get _typeFilter => _filter(includeWarmups);

  static String _filter(bool includeWarmups) =>
      includeWarmups ? '' : "WHERE type <> 'warmup'";

  static String _range(
    String column, {
    bool hasFrom = false,
    bool hasTo = false,
  }) => [
    if (hasFrom) '$column >= ?',
    if (hasTo) '$column <= ?',
    if (!hasFrom && !hasTo) '1',
  ].join(' AND ');

  /// The rows of the `completed_sets` view in a day range. The cross joins
  /// make SQLite start at `workouts`, and the unary plus hides the status index,
  /// so a range uses the day index. The view itself allows no such hints.
  static String _setsIn({bool hasFrom = false, bool hasTo = false}) => '''
    (SELECT w.id AS workout_id, w.day, we.exercise_id, s.type, s.reps
     FROM workouts w
     CROSS JOIN workout_exercises we ON we.workout_id = w.id
     CROSS JOIN workout_sets s ON s.workout_exercise_id = we.id
     WHERE +w.status = 'completed' AND s.is_completed = 1
       AND ${_range('w.day', hasFrom: hasFrom, hasTo: hasTo)})
  ''';

  /// Public so a test can check the query plan.
  static String setsPerExerciseSql({
    required bool hasFrom,
    required bool hasTo,
    required bool includeWarmups,
  }) => '''
    SELECT exercise_id, COUNT(*) AS sets
    FROM ${_setsIn(hasFrom: hasFrom, hasTo: hasTo)}
    ${_filter(includeWarmups)}
    GROUP BY exercise_id
  ''';

  Future<List<QueryRow>> _select(String sql, int? fromDay, int? toDay) =>
      db
          .customSelect(
            sql,
            variables: [
              if (fromDay != null) Variable.withInt(fromDay),
              if (toDay != null) Variable.withInt(toDay),
            ],
          )
          .get();

  /// Totals per trained day. Workout columns and repetitions need two queries,
  /// because a join would count each workout once per set.
  Future<Map<int, PeriodTotals>> _dailyTotals(int? fromDay, int? toDay) async {
    final hasFrom = fromDay != null;
    final hasTo = toDay != null;
    final (volume, sets) =
        includeWarmups
            ? (
              'working_volume_kg + warmup_volume_kg',
              'working_sets + warmup_sets',
            )
            : ('working_volume_kg', 'working_sets');
    final (workouts, reps) =
        await (
          _select(
            '''
            SELECT day, COUNT(*) AS workouts, SUM(duration_s) AS duration,
              SUM($volume) AS volume, SUM($sets) AS sets,
              SUM(record_count) AS records
            FROM workouts
            WHERE +status = 'completed'
              AND ${_range('day', hasFrom: hasFrom, hasTo: hasTo)}
            GROUP BY day ORDER BY day
            ''',
            fromDay,
            toDay,
          ),
          _select(
            '''
            SELECT day, SUM(COALESCE(reps, 0)) AS reps
            FROM ${_setsIn(hasFrom: hasFrom, hasTo: hasTo)}
            $_typeFilter GROUP BY day
            ''',
            fromDay,
            toDay,
          ),
        ).wait;
    final repsByDay = {
      for (final r in reps) r.read<int>('day'): r.read<int>('reps'),
    };
    return {
      for (final r in workouts)
        r.read<int>('day'): PeriodTotals(
          workouts: r.read<int>('workouts'),
          durationS: r.read<int>('duration'),
          volumeKg: r.read<double>('volume'),
          sets: r.read<int>('sets'),
          reps: repsByDay[r.read<int>('day')] ?? 0,
          records: r.read<int>('records'),
        ),
    };
  }

  Future<List<({Exercise exercise, int sets})>> _withExercises(
    List<QueryRow> rows,
  ) async {
    final exercises = await loadExercises(
      db,
      rows.map((r) => r.read<String>('exercise_id')),
    );
    return [
      for (final row in rows)
        (
          exercise: exercises[row.read<String>('exercise_id')]!,
          sets: row.read<int>('sets'),
        ),
    ];
  }

  int _bucketOf(StatsBucket b, int day) =>
      bucketStartOf(b, day, firstWeekday: firstWeekday);

  Map<int, T> _emptyBuckets<T>(
    StatsBucket b,
    Iterable<int> trainedDays,
    T Function() create, {
    int? fromDay,
    int? toDay,
  }) {
    final days = trainedDays.toList()..sort();
    final from = fromDay ?? days.firstOrNull;
    final to = toDay ?? days.lastOrNull;
    if (from == null || to == null) return {};
    return {
      for (final start in bucketStarts(
        b,
        fromDay: from,
        toDay: to,
        firstWeekday: firstWeekday,
      ))
        start: create(),
    };
  }

  static PeriodTotals _add(PeriodTotals a, PeriodTotals b) => PeriodTotals(
    workouts: a.workouts + b.workouts,
    durationS: a.durationS + b.durationS,
    volumeKg: a.volumeKg + b.volumeKg,
    sets: a.sets + b.sets,
    reps: a.reps + b.reps,
    records: a.records + b.records,
  );
}
