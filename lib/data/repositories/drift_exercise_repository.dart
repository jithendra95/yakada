import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../core/ids.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import 'mappers.dart';

class DriftExerciseRepository implements ExerciseRepository {
  DriftExerciseRepository(
    this._db, {
    required void Function() onHistoryChanged,
    Clock clock = DateTime.now,
  }) : _onHistoryChanged = onHistoryChanged,
       _clock = clock;

  final AppDatabase _db;
  final void Function() _onHistoryChanged;
  final Clock _clock;

  @override
  Stream<List<Exercise>> watchAll({bool includeArchived = false}) {
    final e = _db.exercises;
    final m = _db.exerciseMuscles;
    final query = _db.select(e).join([
      leftOuterJoin(m, m.exerciseId.equalsExp(e.id)),
    ])..orderBy([
      OrderingTerm.asc(e.name.collate(Collate.noCase)),
      OrderingTerm.asc(e.id),
    ]);
    if (!includeArchived) query.where(e.isArchived.equals(false));
    return query.watch().map((rows) {
      final exercises = <String, ExerciseRow>{};
      final muscles = <String, List<ExerciseMuscleRow>>{};
      for (final row in rows) {
        final exercise = row.readTable(e);
        exercises[exercise.id] = exercise;
        final muscle = row.readTableOrNull(m);
        if (muscle != null) (muscles[exercise.id] ??= []).add(muscle);
      }
      return [
        for (final row in exercises.values)
          exerciseFromRow(row, muscles[row.id] ?? const []),
      ];
    });
  }

  @override
  Future<Exercise?> getById(String id) async =>
      (await loadExercises(_db, [id]))[id];

  @override
  Future<List<Exercise>> getByIds(List<String> ids) async {
    final found = await loadExercises(_db, ids);
    return [
      for (final id in ids)
        if (found[id] case final e?) e,
    ];
  }

  @override
  Future<List<String>> recentIds({int limit = 10}) async {
    final rows =
        await _db
            .customSelect(
              '''
              SELECT we.exercise_id AS id, MAX(w.started_at) AS last
              FROM workout_exercises we
              JOIN workouts w ON w.id = we.workout_id
              JOIN exercises e ON e.id = we.exercise_id
              WHERE w.status = 'completed' AND e.is_archived = 0
              GROUP BY we.exercise_id
              ORDER BY last DESC, id
              LIMIT ?
              ''',
              variables: [Variable.withInt(limit)],
            )
            .get();
    return [for (final row in rows) row.read<String>('id')];
  }

  @override
  Future<String> createCustom(ExerciseDraft draft) => _db.transaction(() async {
    final id = newId();
    await _db
        .into(_db.exercises)
        .insert(
          ExercisesCompanion.insert(
            id: id,
            name: _validName(draft),
            equipment: draft.equipment,
            type: draft.type,
            instructions: Value(jsonEncode(draft.instructions)),
            imagePath: Value(draft.imagePath),
            isCustom: const Value(true),
            createdAt: toMillis(_clock()),
          ),
        );
    await _writeMuscles(id, draft);
    return id;
  });

  @override
  Future<void> updateCustom(String id, ExerciseDraft draft) async {
    await _db.transaction(() async {
      final row = await _customRow(id);
      if (row.type != draft.type) {
        throw StateError('The type of an exercise cannot change.');
      }
      await (_db.update(_db.exercises)..where((t) => t.id.equals(id))).write(
        ExercisesCompanion(
          name: Value(_validName(draft)),
          equipment: Value(draft.equipment),
          instructions: Value(jsonEncode(draft.instructions)),
          imagePath: Value(draft.imagePath),
        ),
      );
      await (_db.delete(_db.exerciseMuscles)
        ..where((t) => t.exerciseId.equals(id))).go();
      await _writeMuscles(id, draft);
    });
    // Logged workouts and statistics show the name and the muscles.
    _onHistoryChanged();
  }

  @override
  Future<String> duplicate(String id) async {
    final source = await getById(id);
    if (source == null) throw StateError('Exercise $id does not exist.');
    final draft = ExerciseDraft.fromExercise(source);
    return createCustom(draft.copyWith(name: '${source.name} (copy)'));
  }

  /// Never deletes the row. An unsaved routine or a workout draft can hold an
  /// exercise that no row uses yet, and could not save without it.
  @override
  Future<void> archive(String id) => _db.transaction(() async {
    await _customRow(id);
    await _update(id, const ExercisesCompanion(isArchived: Value(true)));
  });

  @override
  Future<void> setPinnedNote(String id, String? note) {
    final text = note?.trim() ?? '';
    return _update(
      id,
      ExercisesCompanion(pinnedNote: Value(text.isEmpty ? null : text)),
    );
  }

  @override
  Future<void> setRestSeconds(String id, int? seconds) =>
      _update(id, ExercisesCompanion(restSeconds: Value(seconds)));

  Future<void> _update(String id, ExercisesCompanion values) =>
      (_db.update(_db.exercises)..where((t) => t.id.equals(id))).write(values);

  Future<ExerciseRow> _customRow(String id) async {
    final row =
        await (_db.select(_db.exercises)
          ..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) throw StateError('Exercise $id does not exist.');
    if (!row.isCustom) {
      throw StateError('Built-in exercises cannot be edited or deleted.');
    }
    return row;
  }

  String _validName(ExerciseDraft draft) {
    final name = draft.name.trim();
    if (name.isEmpty) throw ArgumentError.value(draft.name, 'name', 'Empty');
    return name;
  }

  Future<void> _writeMuscles(String id, ExerciseDraft draft) => _db.batch(
    (batch) => batch.insertAll(
      _db.exerciseMuscles,
      muscleRows(id, draft.primaryMuscle, draft.secondaryMuscles),
    ),
  );
}

List<ExerciseMusclesCompanion> muscleRows(
  String exerciseId,
  Muscle primary,
  List<Muscle> secondary,
) => [
  ExerciseMusclesCompanion.insert(
    exerciseId: exerciseId,
    muscle: primary,
    isPrimary: true,
  ),
  for (final muscle in secondary.toSet())
    if (muscle != primary)
      ExerciseMusclesCompanion.insert(
        exerciseId: exerciseId,
        muscle: muscle,
        isPrimary: false,
      ),
];
