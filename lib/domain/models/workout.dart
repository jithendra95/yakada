import 'package:collection/collection.dart';

import 'enums.dart';
import 'exercise.dart';
import 'record.dart';

/// Values in canonical units: kilograms, seconds, metres.
class SetValues {
  const SetValues({this.weightKg, this.reps, this.durationS, this.distanceM});

  final double? weightKg;
  final int? reps;
  final int? durationS;
  final double? distanceM;

  bool get isEmpty =>
      weightKg == null &&
      reps == null &&
      durationS == null &&
      distanceM == null;

  num? operator [](SetField field) => switch (field) {
    SetField.weight => weightKg,
    SetField.reps => reps,
    SetField.duration => durationS,
    SetField.distance => distanceM,
  };

  /// Returns a copy with [field] set to [value]. Null clears the field.
  SetValues withField(SetField field, num? value) => switch (field) {
    SetField.weight => copyWith(weightKg: () => value?.toDouble()),
    SetField.reps => copyWith(reps: () => value?.round()),
    SetField.duration => copyWith(durationS: () => value?.round()),
    SetField.distance => copyWith(distanceM: () => value?.toDouble()),
  };

  /// Fills empty fields from [other].
  SetValues orElse(SetValues? other) => SetValues(
    weightKg: weightKg ?? other?.weightKg,
    reps: reps ?? other?.reps,
    durationS: durationS ?? other?.durationS,
    distanceM: distanceM ?? other?.distanceM,
  );

  SetValues copyWith({
    double? Function()? weightKg,
    int? Function()? reps,
    int? Function()? durationS,
    double? Function()? distanceM,
  }) => SetValues(
    weightKg: weightKg != null ? weightKg() : this.weightKg,
    reps: reps != null ? reps() : this.reps,
    durationS: durationS != null ? durationS() : this.durationS,
    distanceM: distanceM != null ? distanceM() : this.distanceM,
  );

  @override
  bool operator ==(Object other) =>
      other is SetValues &&
      other.weightKg == weightKg &&
      other.reps == reps &&
      other.durationS == durationS &&
      other.distanceM == distanceM;

  @override
  int get hashCode => Object.hash(weightKg, reps, durationS, distanceM);

  @override
  String toString() =>
      'SetValues($weightKg kg, $reps, $durationS s, $distanceM m)';
}

/// Planned values. A fixed rep target has equal [repsMin] and [repsMax].
class SetTargets {
  const SetTargets({
    this.weightKg,
    this.repsMin,
    this.repsMax,
    this.durationS,
    this.distanceM,
  });

  /// Targets that repeat [values] exactly.
  factory SetTargets.fromValues(SetValues values) => SetTargets(
    weightKg: values.weightKg,
    repsMin: values.reps,
    repsMax: values.reps,
    durationS: values.durationS,
    distanceM: values.distanceM,
  );

  final double? weightKg;
  final int? repsMin;
  final int? repsMax;
  final int? durationS;
  final double? distanceM;

  bool get hasRepRange =>
      repsMin != null && repsMax != null && repsMin != repsMax;

  /// The values to use as placeholders. A rep range yields its lower bound.
  SetValues get asValues => SetValues(
    weightKg: weightKg,
    reps: repsMin ?? repsMax,
    durationS: durationS,
    distanceM: distanceM,
  );

  SetTargets copyWith({
    double? Function()? weightKg,
    int? Function()? repsMin,
    int? Function()? repsMax,
    int? Function()? durationS,
    double? Function()? distanceM,
  }) => SetTargets(
    weightKg: weightKg != null ? weightKg() : this.weightKg,
    repsMin: repsMin != null ? repsMin() : this.repsMin,
    repsMax: repsMax != null ? repsMax() : this.repsMax,
    durationS: durationS != null ? durationS() : this.durationS,
    distanceM: distanceM != null ? distanceM() : this.distanceM,
  );

  @override
  bool operator ==(Object other) =>
      other is SetTargets &&
      other.weightKg == weightKg &&
      other.repsMin == repsMin &&
      other.repsMax == repsMax &&
      other.durationS == durationS &&
      other.distanceM == distanceM;

  @override
  int get hashCode =>
      Object.hash(weightKg, repsMin, repsMax, durationS, distanceM);
}

class WorkoutSet {
  const WorkoutSet({
    required this.id,
    this.position = 0,
    this.type = SetType.normal,
    this.values = const SetValues(),
    this.targets = const SetTargets(),
    this.rpe,
    this.isCompleted = false,
    this.completedAt,
    this.loadKg,
    this.volumeKg,
    this.e1rmKg,
  });

  final String id;
  final int position;
  final SetType type;
  final SetValues values;
  final SetTargets targets;
  final double? rpe;
  final bool isCompleted;
  final DateTime? completedAt;

  /// Derived on save for completed workouts. Null while logging.
  final double? loadKg;
  final double? volumeKg;
  final double? e1rmKg;

  WorkoutSet copyWith({
    String? id,
    int? position,
    SetType? type,
    SetValues? values,
    SetTargets? targets,
    double? Function()? rpe,
    bool? isCompleted,
    DateTime? Function()? completedAt,
    double? Function()? loadKg,
    double? Function()? volumeKg,
    double? Function()? e1rmKg,
  }) => WorkoutSet(
    id: id ?? this.id,
    position: position ?? this.position,
    type: type ?? this.type,
    values: values ?? this.values,
    targets: targets ?? this.targets,
    rpe: rpe != null ? rpe() : this.rpe,
    isCompleted: isCompleted ?? this.isCompleted,
    completedAt: completedAt != null ? completedAt() : this.completedAt,
    loadKg: loadKg != null ? loadKg() : this.loadKg,
    volumeKg: volumeKg != null ? volumeKg() : this.volumeKg,
    e1rmKg: e1rmKg != null ? e1rmKg() : this.e1rmKg,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkoutSet &&
          other.id == id &&
          other.position == position &&
          other.type == type &&
          other.values == values &&
          other.targets == targets &&
          other.rpe == rpe &&
          other.isCompleted == isCompleted &&
          other.completedAt == completedAt &&
          other.loadKg == loadKg &&
          other.volumeKg == volumeKg &&
          other.e1rmKg == e1rmKg;

  @override
  int get hashCode => Object.hash(
    id,
    position,
    type,
    values,
    targets,
    rpe,
    isCompleted,
    completedAt,
    loadKg,
    volumeKg,
    e1rmKg,
  );

  @override
  String toString() => 'WorkoutSet($id, ${type.name}, $values, $isCompleted)';
}

class WorkoutExercise {
  const WorkoutExercise({
    required this.id,
    required this.exercise,
    this.position = 0,
    this.supersetGroup,
    this.restSeconds,
    this.notes,
    this.sets = const [],
  });

  final String id;
  final Exercise exercise;
  final int position;
  final int? supersetGroup;

  /// Null falls back to the exercise, then to settings. Zero is off.
  final int? restSeconds;
  final String? notes;
  final List<WorkoutSet> sets;

  WorkoutExercise copyWith({
    String? id,
    Exercise? exercise,
    int? position,
    int? Function()? supersetGroup,
    int? Function()? restSeconds,
    String? Function()? notes,
    List<WorkoutSet>? sets,
  }) => WorkoutExercise(
    id: id ?? this.id,
    exercise: exercise ?? this.exercise,
    position: position ?? this.position,
    supersetGroup: supersetGroup != null ? supersetGroup() : this.supersetGroup,
    restSeconds: restSeconds != null ? restSeconds() : this.restSeconds,
    notes: notes != null ? notes() : this.notes,
    sets: sets ?? this.sets,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkoutExercise &&
          other.id == id &&
          other.exercise == exercise &&
          other.position == position &&
          other.supersetGroup == supersetGroup &&
          other.restSeconds == restSeconds &&
          other.notes == notes &&
          const ListEquality<WorkoutSet>().equals(other.sets, sets);

  @override
  int get hashCode => Object.hash(
    id,
    exercise,
    position,
    supersetGroup,
    restSeconds,
    notes,
    Object.hashAll(sets),
  );
}

/// Elapsed time as an accumulator plus the start of the current run.
class SessionClock {
  const SessionClock({this.accumulatedS = 0, this.runningSince});

  final int accumulatedS;

  /// Null while paused.
  final DateTime? runningSince;

  bool get isRunning => runningSince != null;

  @override
  bool operator ==(Object other) =>
      other is SessionClock &&
      other.accumulatedS == accumulatedS &&
      other.runningSince == runningSince;

  @override
  int get hashCode => Object.hash(accumulatedS, runningSince);
}

/// Totals over completed sets, with warm-ups kept apart.
class WorkoutTotals {
  const WorkoutTotals({
    this.workingVolumeKg = 0,
    this.warmupVolumeKg = 0,
    this.workingSets = 0,
    this.warmupSets = 0,
  });

  final double workingVolumeKg;
  final double warmupVolumeKg;
  final int workingSets;
  final int warmupSets;

  double volumeKg({required bool includeWarmups}) =>
      includeWarmups ? workingVolumeKg + warmupVolumeKg : workingVolumeKg;

  int sets({required bool includeWarmups}) =>
      includeWarmups ? workingSets + warmupSets : workingSets;

  @override
  bool operator ==(Object other) =>
      other is WorkoutTotals &&
      other.workingVolumeKg == workingVolumeKg &&
      other.warmupVolumeKg == warmupVolumeKg &&
      other.workingSets == workingSets &&
      other.warmupSets == warmupSets;

  @override
  int get hashCode =>
      Object.hash(workingVolumeKg, warmupVolumeKg, workingSets, warmupSets);
}

class Workout {
  const Workout({
    required this.id,
    required this.title,
    required this.startedAt,
    required this.day,
    this.notes,
    this.routineId,
    this.clock = const SessionClock(),
    this.durationS = 0,
    this.bodyWeightKg,
    this.totals = const WorkoutTotals(),
    this.recordCount = 0,
    this.isActive = false,
    this.photoPath,
  });

  final String id;
  final String title;
  final String? notes;
  final String? routineId;
  final DateTime startedAt;

  /// Local epoch day of [startedAt].
  final int day;
  final SessionClock clock;
  final int durationS;
  final double? bodyWeightKg;
  final WorkoutTotals totals;
  final int recordCount;
  final bool isActive;
  final String? photoPath;

  Workout copyWith({
    String? id,
    String? title,
    String? Function()? notes,
    String? Function()? routineId,
    DateTime? startedAt,
    int? day,
    SessionClock? clock,
    int? durationS,
    double? Function()? bodyWeightKg,
    WorkoutTotals? totals,
    int? recordCount,
    bool? isActive,
    String? Function()? photoPath,
  }) => Workout(
    id: id ?? this.id,
    title: title ?? this.title,
    notes: notes != null ? notes() : this.notes,
    routineId: routineId != null ? routineId() : this.routineId,
    startedAt: startedAt ?? this.startedAt,
    day: day ?? this.day,
    clock: clock ?? this.clock,
    durationS: durationS ?? this.durationS,
    bodyWeightKg: bodyWeightKg != null ? bodyWeightKg() : this.bodyWeightKg,
    totals: totals ?? this.totals,
    recordCount: recordCount ?? this.recordCount,
    isActive: isActive ?? this.isActive,
    photoPath: photoPath != null ? photoPath() : this.photoPath,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Workout &&
          other.id == id &&
          other.title == title &&
          other.notes == notes &&
          other.routineId == routineId &&
          other.startedAt == startedAt &&
          other.day == day &&
          other.clock == clock &&
          other.durationS == durationS &&
          other.bodyWeightKg == bodyWeightKg &&
          other.totals == totals &&
          other.recordCount == recordCount &&
          other.isActive == isActive &&
          other.photoPath == photoPath;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    notes,
    routineId,
    startedAt,
    day,
    clock,
    durationS,
    bodyWeightKg,
    totals,
    recordCount,
    isActive,
    photoPath,
  );
}

class WorkoutDetail {
  const WorkoutDetail({
    required this.workout,
    this.exercises = const [],
    this.records = const [],
  });

  final Workout workout;
  final List<WorkoutExercise> exercises;

  /// Includes baseline records. Filter on [PersonalRecord.isBaseline] for medals.
  final List<PersonalRecord> records;

  WorkoutDetail copyWith({
    Workout? workout,
    List<WorkoutExercise>? exercises,
    List<PersonalRecord>? records,
  }) => WorkoutDetail(
    workout: workout ?? this.workout,
    exercises: exercises ?? this.exercises,
    records: records ?? this.records,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkoutDetail &&
          other.workout == workout &&
          const ListEquality<WorkoutExercise>().equals(
            other.exercises,
            exercises,
          ) &&
          const ListEquality<PersonalRecord>().equals(other.records, records);

  @override
  int get hashCode =>
      Object.hash(workout, Object.hashAll(exercises), Object.hashAll(records));
}

typedef ExercisePreview = ({String exerciseId, String name, int sets});

class WorkoutSummary {
  const WorkoutSummary({
    required this.workout,
    this.preview = const [],
    this.exerciseCount = 0,
  });

  final Workout workout;

  /// The first exercises with their completed set counts.
  final List<ExercisePreview> preview;
  final int exerciseCount;

  @override
  bool operator ==(Object other) =>
      other is WorkoutSummary &&
      other.workout == workout &&
      other.exerciseCount == exerciseCount &&
      const ListEquality<ExercisePreview>().equals(other.preview, preview);

  @override
  int get hashCode =>
      Object.hash(workout, exerciseCount, Object.hashAll(preview));
}

class RestTimerState {
  const RestTimerState({
    required this.workoutId,
    required this.workoutExerciseId,
    required this.endsAt,
    required this.totalSeconds,
    this.setId,
  });

  final String workoutId;
  final String workoutExerciseId;
  final String? setId;
  final DateTime endsAt;
  final int totalSeconds;

  RestTimerState copyWith({DateTime? endsAt, int? totalSeconds}) =>
      RestTimerState(
        workoutId: workoutId,
        workoutExerciseId: workoutExerciseId,
        setId: setId,
        endsAt: endsAt ?? this.endsAt,
        totalSeconds: totalSeconds ?? this.totalSeconds,
      );

  @override
  bool operator ==(Object other) =>
      other is RestTimerState &&
      other.workoutId == workoutId &&
      other.workoutExerciseId == workoutExerciseId &&
      other.setId == setId &&
      other.endsAt == endsAt &&
      other.totalSeconds == totalSeconds;

  @override
  int get hashCode =>
      Object.hash(workoutId, workoutExerciseId, setId, endsAt, totalSeconds);
}

class FinishInput {
  const FinishInput({
    required this.title,
    required this.startedAt,
    required this.durationS,
    this.notes,
    this.photoPath,
  });

  final String title;
  final String? notes;
  final DateTime startedAt;
  final int durationS;
  final String? photoPath;
}

/// Thrown when a workout starts while another one is active.
class ActiveWorkoutExists implements Exception {
  const ActiveWorkoutExists(this.workoutId);

  final String workoutId;

  @override
  String toString() => 'ActiveWorkoutExists($workoutId)';
}
