import '../../domain/models/enums.dart';

extension WeightUnitLabel on WeightUnit {
  String get label => name;
}

extension DistanceUnitLabel on DistanceUnit {
  String get label => name;

  /// Unit for short distances, such as sled pushes.
  String get shortLabel => this == DistanceUnit.km ? 'm' : 'yd';
}

extension LengthUnitLabel on LengthUnit {
  String get label => this == LengthUnit.cm ? 'cm' : 'in';
}

extension ExerciseTypeLabel on ExerciseType {
  String get label => switch (this) {
    ExerciseType.weightReps => 'Weight & reps',
    ExerciseType.bodyweightReps => 'Bodyweight reps',
    ExerciseType.weightedBodyweight => 'Weighted bodyweight',
    ExerciseType.assistedBodyweight => 'Assisted bodyweight',
    ExerciseType.duration => 'Duration',
    ExerciseType.durationWeight => 'Duration & weight',
    ExerciseType.distanceDuration => 'Distance & duration',
    ExerciseType.weightDistance => 'Weight & distance',
  };
}

extension SetTypeLabel on SetType {
  String get label => switch (this) {
    SetType.normal => 'Normal set',
    SetType.warmup => 'Warm-up set',
    SetType.drop => 'Drop set',
    SetType.failure => 'Failure set',
  };

  /// Null for normal sets, which show their number.
  String? get mark => switch (this) {
    SetType.normal => null,
    SetType.warmup => 'W',
    SetType.drop => 'D',
    SetType.failure => 'F',
  };
}

extension EquipmentLabel on Equipment {
  String get label => switch (this) {
    Equipment.none => 'No equipment',
    Equipment.barbell => 'Barbell',
    Equipment.dumbbell => 'Dumbbell',
    Equipment.kettlebell => 'Kettlebell',
    Equipment.machine => 'Machine',
    Equipment.cable => 'Cable',
    Equipment.plate => 'Plate',
    Equipment.band => 'Resistance band',
    Equipment.suspension => 'Suspension',
    Equipment.other => 'Other',
  };
}

extension MuscleLabel on Muscle {
  String get label => switch (this) {
    Muscle.chest => 'Chest',
    Muscle.upperBack => 'Upper back',
    Muscle.lats => 'Lats',
    Muscle.lowerBack => 'Lower back',
    Muscle.traps => 'Traps',
    Muscle.neck => 'Neck',
    Muscle.shoulders => 'Shoulders',
    Muscle.biceps => 'Biceps',
    Muscle.triceps => 'Triceps',
    Muscle.forearms => 'Forearms',
    Muscle.abdominals => 'Abdominals',
    Muscle.quadriceps => 'Quadriceps',
    Muscle.hamstrings => 'Hamstrings',
    Muscle.glutes => 'Glutes',
    Muscle.calves => 'Calves',
    Muscle.abductors => 'Abductors',
    Muscle.adductors => 'Adductors',
    Muscle.cardio => 'Cardio',
    Muscle.fullBody => 'Full body',
    Muscle.other => 'Other',
  };
}

extension RecordKindLabel on RecordKind {
  String get label => switch (this) {
    RecordKind.heaviestWeight => 'Heaviest weight',
    RecordKind.bestE1rm => 'Best 1RM',
    RecordKind.bestSetVolume => 'Best set volume',
    RecordKind.bestSessionVolume => 'Best session volume',
    RecordKind.mostReps => 'Most reps in a set',
    RecordKind.mostSessionReps => 'Most reps in a session',
    RecordKind.longestDuration => 'Best time',
    RecordKind.longestDistance => 'Longest distance',
  };
}

extension ExerciseMetricLabel on ExerciseMetric {
  String get label => switch (this) {
    ExerciseMetric.heaviestWeight => 'Heaviest weight',
    ExerciseMetric.bestE1rm => 'Estimated 1RM',
    ExerciseMetric.bestSetVolume => 'Best set volume',
    ExerciseMetric.sessionVolume => 'Session volume',
    ExerciseMetric.mostReps => 'Most reps',
    ExerciseMetric.totalReps => 'Total reps',
    ExerciseMetric.longestDuration => 'Best time',
    ExerciseMetric.totalDuration => 'Total time',
    ExerciseMetric.longestDistance => 'Longest distance',
    ExerciseMetric.totalDistance => 'Total distance',
    ExerciseMetric.bestPace => 'Best pace',
  };
}

extension BodyMetricLabel on BodyMetric {
  String get label => switch (this) {
    BodyMetric.bodyWeight => 'Body weight',
    BodyMetric.bodyFat => 'Body fat',
    BodyMetric.neck => 'Neck',
    BodyMetric.shoulders => 'Shoulders',
    BodyMetric.chest => 'Chest',
    BodyMetric.waist => 'Waist',
    BodyMetric.abdomen => 'Abdomen',
    BodyMetric.hips => 'Hips',
    BodyMetric.leftBiceps => 'Left biceps',
    BodyMetric.rightBiceps => 'Right biceps',
    BodyMetric.leftForearm => 'Left forearm',
    BodyMetric.rightForearm => 'Right forearm',
    BodyMetric.leftThigh => 'Left thigh',
    BodyMetric.rightThigh => 'Right thigh',
    BodyMetric.leftCalf => 'Left calf',
    BodyMetric.rightCalf => 'Right calf',
  };
}

extension RestSoundLabel on RestSound {
  String get label => switch (this) {
    RestSound.chime => 'Chime',
    RestSound.bell => 'Bell',
    RestSound.beep => 'Beep',
  };
}

extension SoundLevelLabel on SoundLevel {
  String get label => switch (this) {
    SoundLevel.off => 'Off',
    SoundLevel.low => 'Low',
    SoundLevel.normal => 'Normal',
    SoundLevel.high => 'High',
  };
}
