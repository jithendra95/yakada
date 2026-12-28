import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';

const bench = Exercise(
  id: 'ex_barbell_bench_press',
  name: 'Bench Press (Barbell)',
  equipment: Equipment.barbell,
  type: ExerciseType.weightReps,
  primaryMuscle: Muscle.chest,
  secondaryMuscles: [Muscle.shoulders, Muscle.triceps],
  instructions: ['Set up.', 'Lower the bar.', 'Press.'],
);
const squat = Exercise(
  id: 'ex_barbell_back_squat',
  name: 'Back Squat (Barbell)',
  equipment: Equipment.barbell,
  type: ExerciseType.weightReps,
  primaryMuscle: Muscle.quadriceps,
  secondaryMuscles: [Muscle.glutes],
);
const pushUp = Exercise(
  id: 'ex_push_up',
  name: 'Push-up',
  equipment: Equipment.none,
  type: ExerciseType.bodyweightReps,
  primaryMuscle: Muscle.chest,
);
const pullUp = Exercise(
  id: 'ex_pull_up',
  name: 'Pull-up',
  equipment: Equipment.none,
  type: ExerciseType.bodyweightReps,
  usesBodyWeight: true,
  primaryMuscle: Muscle.lats,
  secondaryMuscles: [Muscle.biceps],
);
const weightedPullUp = Exercise(
  id: 'ex_weighted_pull_up',
  name: 'Pull-up (Weighted)',
  equipment: Equipment.plate,
  type: ExerciseType.weightedBodyweight,
  usesBodyWeight: true,
  primaryMuscle: Muscle.lats,
);
const assistedDip = Exercise(
  id: 'ex_assisted_dip',
  name: 'Dip (Assisted)',
  equipment: Equipment.machine,
  type: ExerciseType.assistedBodyweight,
  usesBodyWeight: true,
  primaryMuscle: Muscle.triceps,
);
const plank = Exercise(
  id: 'ex_plank',
  name: 'Plank',
  equipment: Equipment.none,
  type: ExerciseType.duration,
  primaryMuscle: Muscle.abdominals,
);
const weightedPlank = Exercise(
  id: 'ex_weighted_plank',
  name: 'Plank (Weighted)',
  equipment: Equipment.plate,
  type: ExerciseType.durationWeight,
  primaryMuscle: Muscle.abdominals,
);
const running = Exercise(
  id: 'ex_running',
  name: 'Running',
  equipment: Equipment.none,
  type: ExerciseType.distanceDuration,
  primaryMuscle: Muscle.cardio,
);
const sledPush = Exercise(
  id: 'ex_sled_push',
  name: 'Sled Push',
  equipment: Equipment.other,
  type: ExerciseType.weightDistance,
  primaryMuscle: Muscle.quadriceps,
);

/// One exercise per type, plus a second barbell and bodyweight exercise.
const fixtureExercises = [
  bench,
  squat,
  pushUp,
  pullUp,
  weightedPullUp,
  assistedDip,
  plank,
  weightedPlank,
  running,
  sledPush,
];

/// Monday 2 June 2025, 18:00 local time.
final fixtureNow = DateTime(2025, 6, 2, 18);

var _nextId = 0;

/// A completed set by default.
WorkoutSet makeSet({
  String? id,
  double? kg,
  int? reps,
  int? seconds,
  double? metres,
  SetType type = SetType.normal,
  SetTargets targets = const SetTargets(),
  bool done = true,
  int position = 0,
}) => WorkoutSet(
  id: id ?? 'set_${_nextId++}',
  position: position,
  type: type,
  values: SetValues(
    weightKg: kg,
    reps: reps,
    durationS: seconds,
    distanceM: metres,
  ),
  targets: targets,
  isCompleted: done,
);

WorkoutExercise makeItem(
  Exercise exercise,
  List<WorkoutSet> sets, {
  String? id,
  int? superset,
  int position = 0,
  int? restSeconds,
  String? notes,
}) => WorkoutExercise(
  id: id ?? 'we_${_nextId++}',
  exercise: exercise,
  sets: sets,
  supersetGroup: superset,
  position: position,
  restSeconds: restSeconds,
  notes: notes,
);

WorkoutDetail makeWorkout(
  List<WorkoutExercise> exercises, {
  String id = 'w1',
  DateTime? startedAt,
}) {
  final start = startedAt ?? fixtureNow;
  return WorkoutDetail(
    workout: Workout(
      id: id,
      title: 'Workout',
      startedAt: start,
      day: epochDayOf(start),
    ),
    exercises: exercises,
  );
}

/// A routine with targets of [repsMin] to [repsMax] reps for each set.
RoutineDetail makeRoutine(
  Map<Exercise, int> setsPerExercise, {
  String id = 'r1',
  String name = 'Push day',
  String? folderId,
  int repsMin = 8,
  int repsMax = 12,
}) => RoutineDetail(
  routine: Routine(id: id, name: name, folderId: folderId),
  exercises: [
    for (final (i, MapEntry(key: exercise, value: count))
        in setsPerExercise.entries.indexed)
      RoutineExercise(
        id: '${id}_re$i',
        exercise: exercise,
        position: i,
        sets: [
          for (var j = 0; j < count; j++)
            RoutineSet(
              id: '${id}_re${i}_s$j',
              position: j,
              targets: SetTargets(repsMin: repsMin, repsMax: repsMax),
            ),
        ],
      ),
  ],
);
