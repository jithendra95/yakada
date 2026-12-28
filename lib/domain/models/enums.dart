enum ExerciseType {
  weightReps,
  bodyweightReps,
  weightedBodyweight,
  assistedBodyweight,
  duration,
  durationWeight,
  distanceDuration,
  weightDistance,
}

enum SetType { normal, warmup, drop, failure }

enum Equipment {
  none,
  barbell,
  dumbbell,
  kettlebell,
  machine,
  cable,
  plate,
  band,
  suspension,
  other,
}

enum Muscle {
  chest,
  upperBack,
  lats,
  lowerBack,
  traps,
  neck,
  shoulders,
  biceps,
  triceps,
  forearms,
  abdominals,
  quadriceps,
  hamstrings,
  glutes,
  calves,
  abductors,
  adductors,
  cardio,
  fullBody,
  other,
}

enum RecordKind {
  heaviestWeight,
  bestE1rm,
  bestSetVolume,
  bestSessionVolume,
  mostReps,
  mostSessionReps,
  longestDuration,
  longestDistance;

  /// Session records belong to a workout, not to one set.
  bool get isSessionRecord =>
      this == bestSessionVolume || this == mostSessionReps;
}

enum WeightUnit { kg, lb }

enum DistanceUnit { km, mi }

enum LengthUnit { cm, inch }

enum PreviousMode { anyWorkout, sameRoutine }

enum StatsBucket { week, month, year }

enum SetField { weight, reps, duration, distance }

enum ThemePreference { system, light, dark }

enum RestSound { chime, bell, beep }

enum SoundLevel { off, low, normal, high }

/// Chart metrics for one exercise.
enum ExerciseMetric {
  heaviestWeight,
  bestE1rm,
  bestSetVolume,
  sessionVolume,
  mostReps,
  totalReps,
  longestDuration,
  totalDuration,
  longestDistance,
  totalDistance,

  /// Seconds per kilometre. Lower is better.
  bestPace,
}

/// Values are stored in kilograms, percent, or metres.
enum BodyMetric {
  bodyWeight,
  bodyFat,
  neck,
  shoulders,
  chest,
  waist,
  abdomen,
  hips,
  leftBiceps,
  rightBiceps,
  leftForearm,
  rightForearm,
  leftThigh,
  rightThigh,
  leftCalf,
  rightCalf;

  bool get isLength => this != bodyWeight && this != bodyFat;
}

extension ExerciseTypeX on ExerciseType {
  /// Inputs in display order. All of them are required to complete a set.
  List<SetField> get fields => switch (this) {
    ExerciseType.weightReps ||
    ExerciseType.weightedBodyweight ||
    ExerciseType.assistedBodyweight => const [SetField.weight, SetField.reps],
    ExerciseType.bodyweightReps => const [SetField.reps],
    ExerciseType.duration => const [SetField.duration],
    ExerciseType.durationWeight => const [SetField.weight, SetField.duration],
    ExerciseType.distanceDuration => const [
      SetField.distance,
      SetField.duration,
    ],
    ExerciseType.weightDistance => const [SetField.weight, SetField.distance],
  };

  List<RecordKind> get recordKinds => switch (this) {
    ExerciseType.weightReps || ExerciseType.weightedBodyweight => const [
      RecordKind.heaviestWeight,
      RecordKind.bestE1rm,
      RecordKind.bestSetVolume,
      RecordKind.bestSessionVolume,
    ],
    ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
      RecordKind.mostReps,
      RecordKind.mostSessionReps,
    ],
    ExerciseType.duration => const [RecordKind.longestDuration],
    ExerciseType.durationWeight => const [
      RecordKind.heaviestWeight,
      RecordKind.longestDuration,
    ],
    ExerciseType.distanceDuration => const [
      RecordKind.longestDistance,
      RecordKind.longestDuration,
    ],
    ExerciseType.weightDistance => const [
      RecordKind.heaviestWeight,
      RecordKind.longestDistance,
    ],
  };

  List<ExerciseMetric> get metrics => switch (this) {
    ExerciseType.weightReps || ExerciseType.weightedBodyweight => const [
      ExerciseMetric.heaviestWeight,
      ExerciseMetric.bestE1rm,
      ExerciseMetric.bestSetVolume,
      ExerciseMetric.sessionVolume,
      ExerciseMetric.totalReps,
    ],
    ExerciseType.bodyweightReps || ExerciseType.assistedBodyweight => const [
      ExerciseMetric.mostReps,
      ExerciseMetric.totalReps,
    ],
    ExerciseType.duration => const [
      ExerciseMetric.longestDuration,
      ExerciseMetric.totalDuration,
    ],
    ExerciseType.durationWeight => const [
      ExerciseMetric.heaviestWeight,
      ExerciseMetric.longestDuration,
    ],
    ExerciseType.distanceDuration => const [
      ExerciseMetric.longestDistance,
      ExerciseMetric.longestDuration,
      ExerciseMetric.totalDistance,
      ExerciseMetric.bestPace,
    ],
    ExerciseType.weightDistance => const [
      ExerciseMetric.heaviestWeight,
      ExerciseMetric.longestDistance,
    ],
  };

  bool get hasReps => fields.contains(SetField.reps);

  /// RPE describes repetitions in reserve, so timed and distance types skip it.
  bool get allowsRpe => hasReps;
}
