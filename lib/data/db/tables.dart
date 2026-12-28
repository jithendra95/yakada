import 'package:drift/drift.dart';

import '../../domain/models/enums.dart';

// Instants are UTC milliseconds. Days are local epoch days. Weights are
// kilograms and lengths are metres, never rounded.

@DataClassName('ExerciseRow')
class Exercises extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get equipment => textEnum<Equipment>()();
  TextColumn get type => textEnum<ExerciseType>()();
  BoolColumn get usesBodyWeight =>
      boolean().withDefault(const Constant(false))();

  /// JSON list of steps.
  TextColumn get instructions => text().withDefault(const Constant('[]'))();
  TextColumn get imagePath => text().nullable()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  TextColumn get pinnedNote => text().nullable()();
  IntColumn get restSeconds => integer().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ExerciseMuscleRow')
@TableIndex(name: 'exercise_muscles_muscle', columns: {#muscle})
class ExerciseMuscles extends Table {
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get muscle => textEnum<Muscle>()();
  BoolColumn get isPrimary => boolean()();

  @override
  Set<Column> get primaryKey => {exerciseId, muscle};
}

@DataClassName('RoutineFolderRow')
class RoutineFolders extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get position => integer()();
  BoolColumn get isExpanded => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutineRow')
@TableIndex(name: 'routines_folder', columns: {#folderId, #position})
class Routines extends Table {
  TextColumn get id => text()();
  TextColumn get folderId =>
      text().nullable().references(
        RoutineFolders,
        #id,
        onDelete: KeyAction.setNull,
      )();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  IntColumn get position => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutineExerciseRow')
@TableIndex(name: 'routine_exercises_routine', columns: {#routineId, #position})
@TableIndex(name: 'routine_exercises_exercise', columns: {#exerciseId})
class RoutineExercises extends Table {
  TextColumn get id => text()();
  TextColumn get routineId =>
      text().references(Routines, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get position => integer()();
  IntColumn get supersetGroup => integer().nullable()();
  IntColumn get restSeconds => integer().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutineSetRow')
@TableIndex(
  name: 'routine_sets_exercise',
  columns: {#routineExerciseId, #position},
)
class RoutineSets extends Table {
  TextColumn get id => text()();
  TextColumn get routineExerciseId =>
      text().references(RoutineExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get type => textEnum<SetType>()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get repsMin => integer().nullable()();
  IntColumn get repsMax => integer().nullable()();
  IntColumn get durationS => integer().nullable()();
  RealColumn get distanceM => real().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WorkoutRow')
@TableIndex.sql(
  'CREATE INDEX workouts_page ON workouts (status, started_at DESC, id DESC)',
)
@TableIndex.sql(
  "CREATE UNIQUE INDEX one_active ON workouts (status) WHERE status = 'active'",
)
@TableIndex(name: 'workouts_day', columns: {#day})
@TableIndex(name: 'workouts_routine', columns: {#routineId, #startedAt})
class Workouts extends Table {
  TextColumn get id => text()();

  /// [statusActive] or [statusCompleted].
  TextColumn get status => text()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get routineId =>
      text().nullable().references(
        Routines,
        #id,
        onDelete: KeyAction.setNull,
      )();
  IntColumn get startedAt => integer()();
  IntColumn get day => integer()();
  IntColumn get clockAccumulatedS => integer().withDefault(const Constant(0))();
  IntColumn get clockRunningSince => integer().nullable()();
  IntColumn get durationS => integer().withDefault(const Constant(0))();
  RealColumn get bodyWeightKg => real().nullable()();
  RealColumn get workingVolumeKg => real().withDefault(const Constant(0))();
  RealColumn get warmupVolumeKg => real().withDefault(const Constant(0))();
  IntColumn get workingSets => integer().withDefault(const Constant(0))();
  IntColumn get warmupSets => integer().withDefault(const Constant(0))();
  IntColumn get recordCount => integer().withDefault(const Constant(0))();
  TextColumn get photoPath => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (status IN ('active', 'completed'))",
  ];
}

const statusActive = 'active';
const statusCompleted = 'completed';

@DataClassName('WorkoutExerciseRow')
@TableIndex(name: 'workout_exercises_workout', columns: {#workoutId, #position})
@TableIndex(
  name: 'workout_exercises_exercise',
  columns: {#exerciseId, #workoutId},
)
class WorkoutExercises extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get position => integer()();
  IntColumn get supersetGroup => integer().nullable()();
  IntColumn get restSeconds => integer().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WorkoutSetRow')
@TableIndex(
  name: 'workout_sets_exercise',
  columns: {#workoutExerciseId, #position},
)
class WorkoutSets extends Table {
  TextColumn get id => text()();
  TextColumn get workoutExerciseId =>
      text().references(WorkoutExercises, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get type => textEnum<SetType>()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationS => integer().nullable()();
  RealColumn get distanceM => real().nullable()();
  RealColumn get rpe => real().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get completedAt => integer().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  IntColumn get targetRepsMin => integer().nullable()();
  IntColumn get targetRepsMax => integer().nullable()();
  IntColumn get targetDurationS => integer().nullable()();
  RealColumn get targetDistanceM => real().nullable()();
  RealColumn get loadKg => real().nullable()();
  RealColumn get volumeKg => real().nullable()();
  RealColumn get e1rmKg => real().named('e1rm_kg').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RestTimerRow')
class RestTimers extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get workoutExerciseId => text()();
  TextColumn get setId => text().nullable()();
  IntColumn get endsAt => integer()();
  IntColumn get totalSeconds => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (id = 1)'];
}

@DataClassName('PersonalRecordRow')
@TableIndex(
  name: 'personal_records_exercise',
  columns: {#exerciseId, #kind, #achievedAt},
)
@TableIndex(name: 'personal_records_workout', columns: {#workoutId})
@TableIndex(name: 'personal_records_set', columns: {#setId})
class PersonalRecords extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();

  /// Null for session records.
  TextColumn get setId =>
      text().nullable().references(
        WorkoutSets,
        #id,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get kind => textEnum<RecordKind>()();
  RealColumn get value => real()();
  RealColumn get previousValue => real().nullable()();
  BoolColumn get isBaseline => boolean()();
  IntColumn get achievedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MeasurementRow')
class Measurements extends Table {
  IntColumn get day => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get photoPath => text().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {day};
}

@DataClassName('MeasurementValueRow')
class MeasurementValues extends Table {
  IntColumn get day =>
      integer().references(Measurements, #day, onDelete: KeyAction.cascade)();
  TextColumn get metric => textEnum<BodyMetric>()();
  RealColumn get value => real()();

  @override
  Set<Column> get primaryKey => {day, metric};
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();

  /// JSON.
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Checked sets of completed workouts. All statistics read this view, so data
/// of the active workout cannot leak in.
@DataClassName('CompletedSetRow')
abstract class CompletedSets extends View {
  Workouts get w;
  WorkoutExercises get we;
  WorkoutSets get s;

  Expression<String> get setId => s.id;
  Expression<String> get workoutId => w.id;
  Expression<String> get workoutExerciseId => we.id;
  Expression<String> get exerciseId => we.exerciseId;
  Expression<String> get routineId => w.routineId;
  Expression<int> get startedAt => w.startedAt;
  Expression<int> get day => w.day;

  @override
  Query<HasResultSet, Object?> as() => select([
    setId,
    workoutId,
    workoutExerciseId,
    exerciseId,
    routineId,
    startedAt,
    day,
    s.type,
    s.weightKg,
    s.reps,
    s.durationS,
    s.distanceM,
    s.rpe,
    s.loadKg,
    s.volumeKg,
    s.e1rmKg,
  ]).from(s).join([
    innerJoin(we, we.id.equalsExp(s.workoutExerciseId)),
    innerJoin(w, w.id.equalsExp(we.workoutId)),
  ])..where(w.status.equals(statusCompleted) & s.isCompleted.equals(true));
}
