import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../core/epoch_day.dart';
import '../../core/ids.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import 'mappers.dart';
import 'routine_loader.dart';

class DriftActiveWorkoutRepository implements ActiveWorkoutRepository {
  DriftActiveWorkoutRepository(
    this._db, {
    required DerivedDataService derived,
    required void Function() onHistoryChanged,
    Clock clock = DateTime.now,
  }) : _derived = derived,
       _onHistoryChanged = onHistoryChanged,
       _clock = clock;

  final AppDatabase _db;
  final DerivedDataService _derived;
  final void Function() _onHistoryChanged;
  final Clock _clock;

  Selectable<String> get _activeId {
    final query =
        _db.selectOnly(_db.workouts)
          ..addColumns([_db.workouts.id])
          ..where(_db.workouts.status.equals(statusActive));
    return query.map((row) => row.read(_db.workouts.id)!);
  }

  @override
  Stream<String?> watchActiveId() => _activeId.watchSingleOrNull().distinct();

  Future<String> _requireActiveId() async {
    final id = await _activeId.getSingleOrNull();
    if (id == null) throw StateError('No workout is active.');
    return id;
  }

  @override
  Future<WorkoutDetail?> load() => _db.transaction(() async {
    final id = await _activeId.getSingleOrNull();
    if (id == null) return null;
    final row =
        await (_db.select(_db.workouts)
          ..where((t) => t.id.equals(id))).getSingle();
    final bodyWeight = await loadBodyWeightOn(_db, row.day);
    return WorkoutDetail(
      workout: workoutFromRow(row).copyWith(bodyWeightKg: () => bodyWeight),
      exercises: await loadWorkoutExercises(_db, id),
    );
  });

  @override
  Future<String> startEmpty() =>
      _start(title: defaultTitle(_clock()), build: () async => const []);

  @override
  Future<String> startFromRoutine(String routineId) => _db.transaction(
    () async {
      final detail = await loadRoutineDetail(_db, routineId);
      if (detail == null) {
        throw StateError('Routine $routineId does not exist.');
      }
      return _start(
        title: defaultTitle(_clock(), routineName: detail.routine.name),
        routineId: routineId,
        build:
            () async => [
              for (final e in detail.exercises)
                WorkoutExercise(
                  id: newId(),
                  exercise: e.exercise,
                  supersetGroup: e.supersetGroup,
                  restSeconds: e.restSeconds,
                  notes: e.notes,
                  sets: [
                    for (final s in e.sets)
                      WorkoutSet(id: newId(), type: s.type, targets: s.targets),
                  ],
                ),
            ],
      );
    },
  );

  @override
  Future<String> startFromWorkout(String workoutId) =>
      _db.transaction(() async {
        final source =
            await (_db.select(_db.workouts)
              ..where((t) => t.id.equals(workoutId))).getSingleOrNull();
        if (source == null) {
          throw StateError('Workout $workoutId does not exist.');
        }
        return _start(
          title: source.title,
          build:
              () async => [
                for (final e in await loadWorkoutExercises(_db, workoutId))
                  WorkoutExercise(
                    id: newId(),
                    exercise: e.exercise,
                    supersetGroup: e.supersetGroup,
                    restSeconds: e.restSeconds,
                    sets: [
                      for (final s in e.sets)
                        WorkoutSet(
                          id: newId(),
                          type: s.type,
                          targets: SetTargets.fromValues(s.values),
                        ),
                    ],
                  ),
              ],
        );
      });

  Future<String> _start({
    required String title,
    required Future<List<WorkoutExercise>> Function() build,
    String? routineId,
  }) => _db.transaction(() async {
    final active = await _activeId.getSingleOrNull();
    if (active != null) throw ActiveWorkoutExists(active);
    final id = newId();
    final now = _clock();
    await _db
        .into(_db.workouts)
        .insert(
          WorkoutsCompanion.insert(
            id: id,
            status: statusActive,
            title: title,
            routineId: Value(routineId),
            startedAt: toMillis(now),
            day: epochDayOf(now),
            clockRunningSince: Value(toMillis(now)),
          ),
        );
    final exercises = await build();
    await _db.batch((batch) {
      for (final (i, exercise) in exercises.indexed) {
        batch.insert(
          _db.workoutExercises,
          workoutExerciseToRow(exercise.copyWith(position: i), id),
        );
        batch.insertAll(_db.workoutSets, [
          for (final (j, set) in exercise.sets.indexed)
            workoutSetToRow(set.copyWith(position: j), exercise.id),
        ]);
      }
    });
    return id;
  });

  @override
  Future<void> saveHeader(Workout w) => (_db.update(_db.workouts)
    ..where((t) => t.id.equals(w.id) & t.status.equals(statusActive))).write(
    WorkoutsCompanion(
      title: Value(w.title),
      notes: Value(w.notes),
      startedAt: Value(toMillis(w.startedAt)),
      day: Value(epochDayOf(w.startedAt)),
      clockAccumulatedS: Value(w.clock.accumulatedS),
      clockRunningSince: Value(w.clock.runningSince?.millisecondsSinceEpoch),
      durationS: Value(w.durationS),
      photoPath: Value(w.photoPath),
    ),
  );

  @override
  Future<void> upsertExercises(List<WorkoutExercise> items) async {
    if (items.isEmpty) return;
    await _db.transaction(() async {
      final workoutId = await _requireActiveId();
      await _db.batch(
        (batch) => batch.insertAllOnConflictUpdate(_db.workoutExercises, [
          for (final e in items) workoutExerciseToRow(e, workoutId),
        ]),
      );
    });
  }

  @override
  Future<void> upsertSets(Map<String, List<WorkoutSet>> byWorkoutExerciseId) =>
      _db.batch(
        (batch) => batch.insertAllOnConflictUpdate(_db.workoutSets, [
          for (final MapEntry(:key, :value) in byWorkoutExerciseId.entries)
            for (final set in value) workoutSetToRow(set, key),
        ]),
      );

  @override
  Future<void> deleteExercises(List<String> ids) =>
      (_db.delete(_db.workoutExercises)..where((t) => t.id.isIn(ids))).go();

  @override
  Future<void> deleteSets(List<String> ids) =>
      (_db.delete(_db.workoutSets)..where((t) => t.id.isIn(ids))).go();

  /// Public so a test can check the query plan.
  static String previousSessionSql({required bool sameRoutine}) => '''
    SELECT w.id FROM workout_exercises we
    JOIN workouts w ON w.id = we.workout_id
    WHERE we.exercise_id = ? AND w.status = 'completed'
    ${sameRoutine ? 'AND w.routine_id = ?' : ''}
      AND EXISTS (SELECT 1 FROM workout_sets s
                  WHERE s.workout_exercise_id = we.id AND s.is_completed = 1)
    ORDER BY w.started_at DESC, w.id DESC LIMIT 1
  ''';

  @override
  Future<Map<String, List<WorkoutSet>>> previousSets(
    List<String> exerciseIds, {
    String? routineId,
  }) => _db.transaction(() async {
    final result = <String, List<WorkoutSet>>{};
    for (final exerciseId in exerciseIds.toSet()) {
      final session =
          await _db
              .customSelect(
                previousSessionSql(sameRoutine: routineId != null),
                variables: [
                  Variable.withString(exerciseId),
                  if (routineId != null) Variable.withString(routineId),
                ],
              )
              .getSingleOrNull();
      if (session == null) continue;
      final items = _db.workoutExercises;
      final sets = _db.workoutSets;
      final query =
          _db.select(sets).join([
              innerJoin(
                items,
                items.id.equalsExp(sets.workoutExerciseId),
                useColumns: false,
              ),
            ])
            ..where(
              items.workoutId.equals(session.read<String>('id')) &
                  items.exerciseId.equals(exerciseId) &
                  sets.isCompleted.equals(true),
            )
            ..orderBy([
              OrderingTerm.asc(items.position),
              OrderingTerm.asc(sets.position),
            ]);
      result[exerciseId] = [
        for (final row in await query.get())
          workoutSetFromRow(row.readTable(sets)),
      ];
    }
    return result;
  });

  @override
  Future<Map<String, ExerciseBests>> bests(List<String> exerciseIds) async {
    final records = _db.personalRecords;
    final best = records.value.max();
    final query =
        _db.selectOnly(records)
          ..addColumns([records.exerciseId, records.kind, best])
          ..where(records.exerciseId.isIn(exerciseIds))
          ..groupBy([records.exerciseId, records.kind]);
    final values = {for (final id in exerciseIds) id: <RecordKind, double>{}};
    for (final row in await query.get()) {
      values[row.read(records.exerciseId)!]![row.readWithConverter(
            records.kind,
          )!] =
          row.read(best)!;
    }
    return values.map((id, v) => MapEntry(id, ExerciseBests(v)));
  }

  @override
  Future<RestTimerState?> loadRestTimer() async {
    final row = await _db.select(_db.restTimers).getSingleOrNull();
    if (row == null) return null;
    return RestTimerState(
      workoutId: row.workoutId,
      workoutExerciseId: row.workoutExerciseId,
      setId: row.setId,
      endsAt: fromMillis(row.endsAt),
      totalSeconds: row.totalSeconds,
    );
  }

  @override
  Future<void> saveRestTimer(RestTimerState? state) async {
    if (state == null) {
      await _db.delete(_db.restTimers).go();
      return;
    }
    await _db
        .into(_db.restTimers)
        .insertOnConflictUpdate(
          RestTimersCompanion.insert(
            id: const Value(1),
            workoutId: state.workoutId,
            workoutExerciseId: state.workoutExerciseId,
            setId: Value(state.setId),
            endsAt: toMillis(state.endsAt),
            totalSeconds: state.totalSeconds,
          ),
        );
  }

  @override
  Future<String> finish(FinishInput input) async {
    final id = await _db.transaction(() async {
      final id = await _requireActiveId();
      final kept = <WorkoutExercise>[];
      final dropped = <String>[];
      final unchecked = <String>[];
      for (final e in await loadWorkoutExercises(_db, id)) {
        final done = e.sets.where((s) => s.isCompleted).toList();
        if (done.isEmpty) {
          dropped.add(e.id);
          continue;
        }
        unchecked.addAll(e.sets.where((s) => !s.isCompleted).map((s) => s.id));
        kept.add(
          e.copyWith(
            position: kept.length,
            sets: [for (final (i, s) in done.indexed) s.copyWith(position: i)],
          ),
        );
      }
      if (kept.isEmpty) {
        throw StateError('Complete at least one set before you finish.');
      }
      await deleteExercises(dropped);
      await deleteSets(unchecked);
      final exercises = normaliseSupersets(kept);
      await upsertExercises(exercises);
      await upsertSets({for (final e in exercises) e.id: e.sets});
      await saveRestTimer(null);
      await (_db.update(_db.workouts)..where((t) => t.id.equals(id))).write(
        WorkoutsCompanion(
          status: const Value(statusCompleted),
          title: Value(input.title),
          notes: Value(input.notes),
          startedAt: Value(toMillis(input.startedAt)),
          day: Value(epochDayOf(input.startedAt)),
          clockAccumulatedS: Value(input.durationS),
          clockRunningSince: const Value(null),
          durationS: Value(input.durationS),
          photoPath: Value(input.photoPath),
        ),
      );
      await _derived.recomputeWorkouts({id});
      return id;
    });
    _onHistoryChanged();
    return id;
  }

  @override
  Future<void> discard() =>
      (_db.delete(_db.workouts)
        ..where((t) => t.status.equals(statusActive))).go();
}
