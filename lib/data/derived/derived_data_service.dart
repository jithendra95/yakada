import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../core/ids.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../repositories/mappers.dart';

/// Recomputes everything that follows from completed sets: load, volume, 1RM,
/// workout totals, and personal records.
///
/// Every write to completed data must call this service. It does not bump the
/// history revision; the caller does.
class DerivedDataService {
  DerivedDataService(
    this._db, {
    required Future<bool> Function() includeWarmups,
  }) : _includeWarmups = includeWarmups;

  final AppDatabase _db;
  final Future<bool> Function() _includeWarmups;

  /// Recomputes sets and totals of [workoutIds], then the records of every
  /// exercise in them.
  Future<void> recomputeWorkouts(Set<String> workoutIds) async {
    if (workoutIds.isEmpty) return;
    await _db.transaction(() async {
      final exerciseIds = await _recomputeTotals(workoutIds);
      await recomputeExercises(exerciseIds);
    });
  }

  /// Rebuilds the records of [exerciseIds] and the record counts they affect.
  Future<void> recomputeExercises(Set<String> exerciseIds) async {
    if (exerciseIds.isEmpty) return;
    await _db.transaction(() => _recomputeRecords(exerciseIds));
  }

  Future<void> recomputeAll() => _db.transaction(() async {
    await _recomputeTotals(null);
    await _recomputeRecords(null);
  });

  /// Null means every completed workout. Returns the exercises involved.
  Future<Set<String>> _recomputeTotals(Set<String>? workoutIds) async {
    final workouts =
        await (_db.select(_db.workouts)..where((t) {
          final completed = t.status.equals(statusCompleted);
          return workoutIds == null
              ? completed
              : completed & t.id.isIn(workoutIds);
        })).get();
    if (workouts.isEmpty) return {};

    final sets = _db.workoutSets;
    final items = _db.workoutExercises;
    final query = _db.select(sets).join([
      innerJoin(items, items.id.equalsExp(sets.workoutExerciseId)),
      innerJoin(
        _db.workouts,
        _db.workouts.id.equalsExp(items.workoutId),
        useColumns: false,
      ),
    ])..where(_db.workouts.status.equals(statusCompleted));
    if (workoutIds != null) query.where(items.workoutId.isIn(workoutIds));
    final rows = await query.get();
    final byWorkout = rows.groupListsBy((r) => r.readTable(items).workoutId);
    final exercises = await loadExercises(
      _db,
      rows.map((r) => r.readTable(items).exerciseId),
    );
    final bodyWeights = await _bodyWeights();

    await _db.batch((batch) {
      for (final workout in workouts) {
        final bodyWeight = _bodyWeightOn(bodyWeights, workout.day);
        final grouped = <WorkoutExercise>[];
        for (final row in byWorkout[workout.id] ?? const <TypedResult>[]) {
          final set = row.readTable(sets);
          final exercise = exercises[row.readTable(items).exerciseId]!;
          final values = workoutSetFromRow(set).values;
          final load = effectiveLoadKg(
            type: exercise.type,
            usesBodyWeight: exercise.usesBodyWeight,
            weightKg: values.weightKg,
            bodyWeightKg: bodyWeight,
          );
          final volume = setVolumeKg(
            type: exercise.type,
            usesBodyWeight: exercise.usesBodyWeight,
            values: values,
            bodyWeightKg: bodyWeight,
          );
          final e1rm = epley1Rm(load, values.reps);
          if (set.loadKg != load ||
              set.volumeKg != volume ||
              set.e1rmKg != e1rm) {
            batch.update(
              sets,
              WorkoutSetsCompanion(
                loadKg: Value(load),
                volumeKg: Value(volume),
                e1rmKg: Value(e1rm),
              ),
              where: (t) => t.id.equals(set.id),
            );
          }
          grouped.add(
            WorkoutExercise(
              id: set.workoutExerciseId,
              exercise: exercise,
              sets: [workoutSetFromRow(set)],
            ),
          );
        }
        final totals = computeTotals(grouped, bodyWeightKg: bodyWeight);
        if (workoutFromRow(workout).totals != totals ||
            workout.bodyWeightKg != bodyWeight) {
          batch.update(
            _db.workouts,
            WorkoutsCompanion(
              bodyWeightKg: Value(bodyWeight),
              workingVolumeKg: Value(totals.workingVolumeKg),
              warmupVolumeKg: Value(totals.warmupVolumeKg),
              workingSets: Value(totals.workingSets),
              warmupSets: Value(totals.warmupSets),
            ),
            where: (t) => t.id.equals(workout.id),
          );
        }
      }
    });
    return exercises.keys.toSet();
  }

  /// Null means every exercise.
  Future<void> _recomputeRecords(Set<String>? exerciseIds) async {
    final includeWarmups = await _includeWarmups();
    final sets = _db.workoutSets;
    final items = _db.workoutExercises;
    final workouts = _db.workouts;
    final query =
        _db.select(sets).join([
            innerJoin(items, items.id.equalsExp(sets.workoutExerciseId)),
            innerJoin(
              workouts,
              workouts.id.equalsExp(items.workoutId),
              useColumns: false,
            ),
          ])
          ..where(
            workouts.status.equals(statusCompleted) &
                sets.isCompleted.equals(true),
          )
          ..orderBy([
            OrderingTerm.asc(workouts.startedAt),
            OrderingTerm.asc(workouts.id),
            OrderingTerm.asc(items.position),
            OrderingTerm.asc(sets.position),
          ]);
    if (exerciseIds != null) query.where(items.exerciseId.isIn(exerciseIds));
    final rows = await query.get();
    final byExercise = rows.groupListsBy((r) => r.readTable(items).exerciseId);
    final exercises = await loadExercises(_db, byExercise.keys);
    // Joined columns would repeat each workout on every set and fill the memory.
    final workoutRows =
        await (_db.select(workouts)
          ..where((t) => t.status.equals(statusCompleted))).get();
    final workoutById = {for (final w in workoutRows) w.id: w};

    final records = <PersonalRecord>[];
    for (final MapEntry(key: exerciseId, value: history)
        in byExercise.entries) {
      final sessions = <String, List<TypedResult>>{};
      for (final row in history) {
        (sessions[row.readTable(items).workoutId] ??= []).add(row);
      }
      records.addAll(
        replayRecords(exercises[exerciseId]!, [
          for (final MapEntry(key: id, value: session) in sessions.entries)
            _session(workoutById[id]!, [
              for (final row in session) row.readTable(sets),
            ]),
        ], includeWarmups: includeWarmups),
      );
    }

    final table = _db.personalRecords;
    final old = _db.delete(table);
    if (exerciseIds != null) {
      old.where((t) => t.exerciseId.isIn(exerciseIds));
    }
    await old.go();
    await _db.batch(
      (batch) => batch.insertAll(table, [
        for (final r in records)
          PersonalRecordsCompanion.insert(
            id: newId(),
            exerciseId: r.exerciseId,
            workoutId: r.workoutId,
            setId: Value(r.setId),
            kind: r.kind,
            value: r.value,
            previousValue: Value(r.previousValue),
            isBaseline: r.isBaseline,
            achievedAt: toMillis(r.achievedAt),
          ),
      ]),
    );

    // Workouts can lose or gain records without being edited themselves, so
    // compare every stored count.
    await _db.customUpdate(
      '''
      WITH counts AS (
        SELECT workout_id, COUNT(*) AS n FROM personal_records
        WHERE is_baseline = 0 GROUP BY workout_id
      )
      UPDATE workouts
      SET record_count = COALESCE(
        (SELECT n FROM counts WHERE counts.workout_id = workouts.id), 0)
      WHERE status = 'completed' AND record_count <> COALESCE(
        (SELECT n FROM counts WHERE counts.workout_id = workouts.id), 0)
      ''',
      updates: {_db.workouts},
      updateKind: UpdateKind.update,
    );
  }

  ExerciseSession _session(WorkoutRow workout, List<WorkoutSetRow> sets) =>
      ExerciseSession(
        workoutId: workout.id,
        title: workout.title,
        startedAt: fromMillis(workout.startedAt),
        bodyWeightKg: workout.bodyWeightKg,
        sets: sets.map(workoutSetFromRow).toList(),
      );

  /// Newest first.
  Future<List<MeasurementValueRow>> _bodyWeights() =>
      (_db.select(_db.measurementValues)
            ..where((t) => t.metric.equalsValue(BodyMetric.bodyWeight))
            ..orderBy([(t) => OrderingTerm.desc(t.day)]))
          .get();

  double? _bodyWeightOn(List<MeasurementValueRow> newestFirst, int day) =>
      newestFirst.firstWhereOrNull((m) => m.day <= day)?.value;
}
