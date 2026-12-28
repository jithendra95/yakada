import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../domain/domain.dart';
import '../db/database.dart';
import 'mappers.dart';

Routine routineFromRow(RoutineRow row) => Routine(
  id: row.id,
  folderId: row.folderId,
  name: row.name,
  notes: row.notes,
  position: row.position,
);

Future<RoutineDetail?> loadRoutineDetail(AppDatabase db, String id) async {
  final routine =
      await (db.select(db.routines)
        ..where((t) => t.id.equals(id))).getSingleOrNull();
  if (routine == null) return null;
  final rows =
      await (db.select(db.routineExercises)
            ..where((t) => t.routineId.equals(id))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();
  final setRows =
      await (db.select(db.routineSets)
            ..where((t) => t.routineExerciseId.isIn(rows.map((r) => r.id)))
            ..orderBy([(t) => OrderingTerm.asc(t.position)]))
          .get();
  final sets = setRows.groupListsBy((s) => s.routineExerciseId);
  final exercises = await loadExercises(db, rows.map((r) => r.exerciseId));
  return RoutineDetail(
    routine: routineFromRow(routine),
    exercises: [
      for (final row in rows)
        RoutineExercise(
          id: row.id,
          exercise: exercises[row.exerciseId]!,
          position: row.position,
          supersetGroup: row.supersetGroup,
          restSeconds: row.restSeconds,
          notes: row.notes,
          sets: [
            for (final s in sets[row.id] ?? const <RoutineSetRow>[])
              RoutineSet(
                id: s.id,
                position: s.position,
                type: s.type,
                targets: SetTargets(
                  weightKg: s.weightKg,
                  repsMin: s.repsMin,
                  repsMax: s.repsMax,
                  durationS: s.durationS,
                  distanceM: s.distanceM,
                ),
              ),
          ],
        ),
    ],
  );
}
