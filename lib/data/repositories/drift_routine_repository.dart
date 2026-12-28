import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../core/ids.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../seed/seed_data.dart';
import 'mappers.dart';
import 'routine_loader.dart';

class DriftRoutineRepository implements RoutineRepository {
  DriftRoutineRepository(
    this._db, {
    required Future<List<SeedRoutine>> Function() loadStarters,
    Clock clock = DateTime.now,
  }) : _loadStarters = loadStarters,
       _clock = clock;

  final AppDatabase _db;
  final Future<List<SeedRoutine>> Function() _loadStarters;
  final Clock _clock;

  @override
  Stream<List<RoutineFolder>> watchFolders() => (_db.select(_db.routineFolders)
    ..orderBy([
      (t) => OrderingTerm.asc(t.position),
      (t) => OrderingTerm.asc(t.id),
    ])).watch().map(
    (rows) => [
      for (final row in rows)
        RoutineFolder(
          id: row.id,
          name: row.name,
          position: row.position,
          isExpanded: row.isExpanded,
        ),
    ],
  );

  // `readsFrom` leaves out the workouts table on purpose. Otherwise every
  // write of the live logger would run this query again.
  @override
  Stream<List<RoutineSummary>> watchRoutines() => _db
      .customSelect(
        '''
        SELECT r.*, (
          SELECT MAX(w.started_at) FROM workouts w
          WHERE w.routine_id = r.id AND w.status = 'completed'
        ) AS last_performed
        FROM routines r ORDER BY r.position, r.id
        ''',
        readsFrom: {_db.routines, _db.routineExercises, _db.exercises},
      )
      .watch()
      .asyncMap((rows) async {
        final names =
            await _db.customSelect('''
                  SELECT re.routine_id, e.name FROM routine_exercises re
                  JOIN exercises e ON e.id = re.exercise_id
                  ORDER BY re.routine_id, re.position
                ''').get();
        final byRoutine = names.groupListsBy(
          (r) => r.read<String>('routine_id'),
        );
        return [
          for (final row in rows)
            RoutineSummary(
              routine: routineFromRow(_db.routines.map(row.data)),
              exerciseNames: [
                for (final n
                    in byRoutine[row.read<String>('id')] ?? const <QueryRow>[])
                  n.read<String>('name'),
              ],
              lastPerformed: fromMillisOrNull(
                row.readNullable<int>('last_performed'),
              ),
            ),
        ];
      });

  @override
  Future<RoutineDetail?> getDetail(String id) =>
      _db.transaction(() => loadRoutineDetail(_db, id));

  @override
  Future<String> save(RoutineDetail detail) => _db.transaction(() async {
    final routine = detail.routine;
    final id = routine.id.isEmpty ? newId() : routine.id;
    final now = toMillis(_clock());
    final existing =
        await (_db.select(_db.routines)
          ..where((t) => t.id.equals(id))).getSingleOrNull();
    if (existing == null) {
      await _db
          .into(_db.routines)
          .insert(
            RoutinesCompanion.insert(
              id: id,
              folderId: Value(routine.folderId),
              name: routine.name,
              notes: Value(routine.notes),
              position: (await _siblings(routine.folderId)).length,
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else {
      final moved = existing.folderId != routine.folderId;
      await (_db.update(_db.routines)..where((t) => t.id.equals(id))).write(
        RoutinesCompanion(
          folderId: Value(routine.folderId),
          name: Value(routine.name),
          notes: Value(routine.notes),
          position:
              moved
                  ? Value((await _siblings(routine.folderId)).length)
                  : const Value.absent(),
          updatedAt: Value(now),
        ),
      );
      await (_db.delete(_db.routineExercises)
        ..where((t) => t.routineId.equals(id))).go();
      if (moved) await _writeOrder(await _siblings(existing.folderId));
    }
    await _insertExercises(id, detail.exercises);
    return id;
  });

  Future<void> _insertExercises(
    String routineId,
    List<RoutineExercise> exercises,
  ) => _db.batch((batch) {
    for (final (i, e) in _normalise(exercises).indexed) {
      final id = e.id.isEmpty ? newId() : e.id;
      batch.insert(
        _db.routineExercises,
        RoutineExercisesCompanion.insert(
          id: id,
          routineId: routineId,
          exerciseId: e.exercise.id,
          position: i,
          supersetGroup: Value(e.supersetGroup),
          restSeconds: Value(e.restSeconds),
          notes: Value(e.notes),
        ),
      );
      batch.insertAll(_db.routineSets, [
        for (final (j, s) in e.sets.indexed)
          RoutineSetsCompanion.insert(
            id: s.id.isEmpty ? newId() : s.id,
            routineExerciseId: id,
            position: j,
            type: s.type,
            weightKg: Value(s.targets.weightKg),
            repsMin: Value(s.targets.repsMin),
            repsMax: Value(s.targets.repsMax),
            durationS: Value(s.targets.durationS),
            distanceM: Value(s.targets.distanceM),
          ),
      ]);
    }
  });

  /// Dissolves superset groups with a single member.
  List<RoutineExercise> _normalise(List<RoutineExercise> all) {
    final groups = all.groupListsBy((e) => e.supersetGroup);
    return [
      for (final e in all)
        e.supersetGroup != null && groups[e.supersetGroup]!.length == 1
            ? e.copyWith(supersetGroup: () => null)
            : e,
    ];
  }

  @override
  Future<String> duplicate(String id) => _db.transaction(() async {
    final source = await loadRoutineDetail(_db, id);
    if (source == null) throw StateError('Routine $id does not exist.');
    return save(
      RoutineDetail(
        routine: source.routine.copyWith(
          id: newId(),
          name: '${source.routine.name} (copy)',
        ),
        exercises: [
          for (final e in source.exercises)
            e.copyWith(
              id: newId(),
              sets: [for (final s in e.sets) s.copyWith(id: newId())],
            ),
        ],
      ),
    );
  });

  @override
  Future<void> delete(String id) =>
      (_db.delete(_db.routines)..where((t) => t.id.equals(id))).go();

  Expression<bool> _inFolder($RoutinesTable t, String? folderId) =>
      folderId == null ? t.folderId.isNull() : t.folderId.equals(folderId);

  Future<List<String>> _siblings(String? folderId) async => [
    for (final row
        in await (_db.select(_db.routines)
              ..where((t) => _inFolder(t, folderId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.position),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get())
      row.id,
  ];

  Future<void> _writeOrder(List<String> ids) => _db.batch((batch) {
    for (final (i, id) in ids.indexed) {
      batch.update(
        _db.routines,
        RoutinesCompanion(position: Value(i)),
        where: (t) => t.id.equals(id),
      );
    }
  });

  @override
  Future<void> moveRoutine(
    String id, {
    String? folderId,
    required int position,
  }) => _db.transaction(() async {
    final row =
        await (_db.select(_db.routines)
          ..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) throw StateError('Routine $id does not exist.');
    final target = await _siblings(folderId)
      ..remove(id);
    target.insert(position.clamp(0, target.length), id);
    await (_db.update(_db.routines)..where(
      (t) => t.id.equals(id),
    )).write(RoutinesCompanion(folderId: Value(folderId)));
    await _writeOrder(target);
    if (row.folderId != folderId) {
      await _writeOrder(await _siblings(row.folderId));
    }
  });

  @override
  Future<String> createFolder(String name) => _db.transaction(() async {
    final id = newId();
    final folders = await _db.select(_db.routineFolders).get();
    await _db
        .into(_db.routineFolders)
        .insert(
          RoutineFoldersCompanion.insert(
            id: id,
            name: name.trim(),
            position:
                folders.isEmpty ? 0 : folders.map((f) => f.position).max + 1,
          ),
        );
    return id;
  });

  Future<void> _updateFolder(String id, RoutineFoldersCompanion values) =>
      (_db.update(_db.routineFolders)
        ..where((t) => t.id.equals(id))).write(values);

  @override
  Future<void> renameFolder(String id, String name) =>
      _updateFolder(id, RoutineFoldersCompanion(name: Value(name.trim())));

  @override
  Future<void> setFolderExpanded(String id, bool expanded) =>
      _updateFolder(id, RoutineFoldersCompanion(isExpanded: Value(expanded)));

  @override
  Future<void> reorderFolders(List<String> ids) => _db.batch((batch) {
    for (final (i, id) in ids.indexed) {
      batch.update(
        _db.routineFolders,
        RoutineFoldersCompanion(position: Value(i)),
        where: (t) => t.id.equals(id),
      );
    }
  });

  @override
  Future<void> deleteFolder(String id) => _db.transaction(() async {
    final loose = await _siblings(null);
    final released = await _siblings(id);
    await (_db.delete(_db.routineFolders)..where((t) => t.id.equals(id))).go();
    await _writeOrder([...loose, ...released]);
  });

  @override
  Future<RoutineDetail> draftFromWorkout(String workoutId) =>
      _db.transaction(() async {
        final workout =
            await (_db.select(_db.workouts)
              ..where((t) => t.id.equals(workoutId))).getSingleOrNull();
        if (workout == null) {
          throw StateError('Workout $workoutId does not exist.');
        }
        return RoutineDetail(
          routine: Routine(id: newId(), name: workout.title),
          exercises: [
            for (final (i, e)
                in (await loadWorkoutExercises(_db, workoutId)).indexed)
              RoutineExercise(
                id: newId(),
                exercise: e.exercise,
                position: i,
                supersetGroup: e.supersetGroup,
                restSeconds: e.restSeconds,
                notes: e.notes,
                sets: [
                  for (final (j, s) in e.sets.indexed)
                    RoutineSet(
                      id: newId(),
                      position: j,
                      type: s.type,
                      targets: SetTargets.fromValues(s.values),
                    ),
                ],
              ),
          ],
        );
      });

  @override
  Future<void> updateFromWorkout(String routineId, String workoutId) =>
      _db.transaction(() async {
        final old = await loadRoutineDetail(_db, routineId);
        if (old == null) {
          throw StateError('Routine $routineId does not exist.');
        }
        final draft = await draftFromWorkout(workoutId);
        final unmatched = [...old.exercises];
        final merged = <RoutineExercise>[];
        for (final e in draft.exercises) {
          final match = unmatched.firstWhereOrNull(
            (o) => o.exercise.id == e.exercise.id,
          );
          if (match == null) {
            merged.add(e.copyWith(notes: () => null));
            continue;
          }
          unmatched.remove(match);
          merged.add(
            e.copyWith(
              notes: () => match.notes,
              sets: [
                for (final (i, s) in e.sets.indexed)
                  _keepRepRange(s, _sameSet(e.sets, i, match.sets)),
              ],
            ),
          );
        }
        await save(RoutineDetail(routine: old.routine, exercises: merged));
      });

  /// The old set with the same type and the same rank within that type.
  RoutineSet? _sameSet(List<RoutineSet> sets, int index, List<RoutineSet> old) {
    final type = sets[index].type;
    final rank = sets.take(index).where((s) => s.type == type).length;
    return old.where((s) => s.type == type).elementAtOrNull(rank);
  }

  RoutineSet _keepRepRange(RoutineSet set, RoutineSet? old) {
    if (old == null || !old.targets.hasRepRange) return set;
    return set.copyWith(
      targets: set.targets.copyWith(
        repsMin: () => old.targets.repsMin,
        repsMax: () => old.targets.repsMax,
      ),
    );
  }

  @override
  Future<List<RoutineDetail>> starterTemplates() async {
    final starters = await _loadStarters();
    final exercises = await loadExercises(_db, [
      for (final r in starters)
        for (final e in r.exercises) e.exerciseId,
    ]);
    return [
      for (final r in starters)
        RoutineDetail(
          routine: Routine(id: newId(), name: r.name, notes: r.notes),
          exercises: [
            for (final (i, e) in r.exercises.indexed)
              if (exercises[e.exerciseId] case final exercise?)
                RoutineExercise(
                  id: newId(),
                  exercise: exercise,
                  position: i,
                  supersetGroup: e.superset,
                  restSeconds: e.restSeconds,
                  sets: [
                    for (final (j, s) in e.sets.indexed)
                      RoutineSet(
                        id: newId(),
                        position: j,
                        type: s.type,
                        targets: s.targets,
                      ),
                  ],
                ),
          ],
        ),
    ];
  }
}
