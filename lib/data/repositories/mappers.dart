import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../domain/domain.dart';
import '../db/database.dart';

int toMillis(DateTime d) => d.millisecondsSinceEpoch;

/// Domain instants are always local, so equality works.
DateTime fromMillis(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

DateTime? fromMillisOrNull(int? ms) => ms == null ? null : fromMillis(ms);

Exercise exerciseFromRow(ExerciseRow row, List<ExerciseMuscleRow> muscles) =>
    Exercise(
      id: row.id,
      name: row.name,
      equipment: row.equipment,
      type: row.type,
      usesBodyWeight: row.usesBodyWeight,
      primaryMuscle:
          muscles.firstWhereOrNull((m) => m.isPrimary)?.muscle ?? Muscle.other,
      secondaryMuscles:
          muscles.where((m) => !m.isPrimary).map((m) => m.muscle).toList()
            ..sort((a, b) => a.index.compareTo(b.index)),
      instructions: (jsonDecode(row.instructions) as List).cast<String>(),
      imagePath: row.imagePath,
      isCustom: row.isCustom,
      isArchived: row.isArchived,
      pinnedNote: row.pinnedNote,
      restSeconds: row.restSeconds,
    );

/// Loads exercises by ID, archived ones included. Unknown IDs are absent.
Future<Map<String, Exercise>> loadExercises(
  AppDatabase db,
  Iterable<String> ids,
) async {
  final wanted = ids.toSet();
  if (wanted.isEmpty) return {};
  final rows =
      await (db.select(db.exercises)..where((t) => t.id.isIn(wanted))).get();
  final muscles =
      await (db.select(db.exerciseMuscles)
        ..where((t) => t.exerciseId.isIn(wanted))).get();
  final byExercise = muscles.groupListsBy((m) => m.exerciseId);
  return {
    for (final row in rows)
      row.id: exerciseFromRow(row, byExercise[row.id] ?? const []),
  };
}

WorkoutSet workoutSetFromRow(WorkoutSetRow row) => WorkoutSet(
  id: row.id,
  position: row.position,
  type: row.type,
  values: SetValues(
    weightKg: row.weightKg,
    reps: row.reps,
    durationS: row.durationS,
    distanceM: row.distanceM,
  ),
  targets: SetTargets(
    weightKg: row.targetWeightKg,
    repsMin: row.targetRepsMin,
    repsMax: row.targetRepsMax,
    durationS: row.targetDurationS,
    distanceM: row.targetDistanceM,
  ),
  rpe: row.rpe,
  isCompleted: row.isCompleted,
  completedAt: fromMillisOrNull(row.completedAt),
  loadKg: row.loadKg,
  volumeKg: row.volumeKg,
  e1rmKg: row.e1rmKg,
);

/// Explicit values for every column, so an upsert also clears nulls.
WorkoutSetsCompanion workoutSetToRow(WorkoutSet s, String workoutExerciseId) =>
    WorkoutSetsCompanion.insert(
      id: s.id,
      workoutExerciseId: workoutExerciseId,
      position: s.position,
      type: s.type,
      weightKg: Value(s.values.weightKg),
      reps: Value(s.values.reps),
      durationS: Value(s.values.durationS),
      distanceM: Value(s.values.distanceM),
      rpe: Value(s.rpe),
      isCompleted: Value(s.isCompleted),
      completedAt: Value(s.completedAt?.millisecondsSinceEpoch),
      targetWeightKg: Value(s.targets.weightKg),
      targetRepsMin: Value(s.targets.repsMin),
      targetRepsMax: Value(s.targets.repsMax),
      targetDurationS: Value(s.targets.durationS),
      targetDistanceM: Value(s.targets.distanceM),
      loadKg: Value(s.loadKg),
      volumeKg: Value(s.volumeKg),
      e1rmKg: Value(s.e1rmKg),
    );

WorkoutExercisesCompanion workoutExerciseToRow(
  WorkoutExercise e,
  String workoutId,
) => WorkoutExercisesCompanion.insert(
  id: e.id,
  workoutId: workoutId,
  exerciseId: e.exercise.id,
  position: e.position,
  supersetGroup: Value(e.supersetGroup),
  restSeconds: Value(e.restSeconds),
  notes: Value(e.notes),
);

Workout workoutFromRow(WorkoutRow row) => Workout(
  id: row.id,
  title: row.title,
  notes: row.notes,
  routineId: row.routineId,
  startedAt: fromMillis(row.startedAt),
  day: row.day,
  clock: SessionClock(
    accumulatedS: row.clockAccumulatedS,
    runningSince: fromMillisOrNull(row.clockRunningSince),
  ),
  durationS: row.durationS,
  bodyWeightKg: row.bodyWeightKg,
  totals: WorkoutTotals(
    workingVolumeKg: row.workingVolumeKg,
    warmupVolumeKg: row.warmupVolumeKg,
    workingSets: row.workingSets,
    warmupSets: row.warmupSets,
  ),
  recordCount: row.recordCount,
  isActive: row.status == statusActive,
  photoPath: row.photoPath,
);

PersonalRecord recordFromRow(PersonalRecordRow row) => PersonalRecord(
  exerciseId: row.exerciseId,
  workoutId: row.workoutId,
  setId: row.setId,
  kind: row.kind,
  value: row.value,
  previousValue: row.previousValue,
  isBaseline: row.isBaseline,
  achievedAt: fromMillis(row.achievedAt),
);

/// Loads the exercises and sets of one workout in display order.
Future<List<WorkoutExercise>> loadWorkoutExercises(
  AppDatabase db,
  String workoutId,
) async {
  final rows =
      await (db.select(db.workoutExercises)
            ..where((t) => t.workoutId.equals(workoutId))
            ..orderBy([
              (t) => OrderingTerm.asc(t.position),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
  if (rows.isEmpty) return const [];
  final setRows =
      await (db.select(db.workoutSets)
            ..where((t) => t.workoutExerciseId.isIn(rows.map((r) => r.id)))
            ..orderBy([
              (t) => OrderingTerm.asc(t.position),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
  final sets = setRows.groupListsBy((s) => s.workoutExerciseId);
  final exercises = await loadExercises(db, rows.map((r) => r.exerciseId));
  return [
    for (final row in rows)
      WorkoutExercise(
        id: row.id,
        exercise: exercises[row.exerciseId]!,
        position: row.position,
        supersetGroup: row.supersetGroup,
        restSeconds: row.restSeconds,
        notes: row.notes,
        sets: [...?sets[row.id]?.map(workoutSetFromRow)],
      ),
  ];
}

/// Latest logged body weight on or before [day].
Future<double?> loadBodyWeightOn(AppDatabase db, int day) async {
  final t = db.measurementValues;
  final row =
      await (db.select(t)
            ..where(
              (t) =>
                  t.metric.equalsValue(BodyMetric.bodyWeight) &
                  t.day.isSmallerOrEqualValue(day),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.day)])
            ..limit(1))
          .getSingleOrNull();
  return row?.value;
}
