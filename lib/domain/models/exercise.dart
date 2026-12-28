import 'package:collection/collection.dart';

import 'enums.dart';

const _listEquality = ListEquality<Object?>();

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.equipment,
    required this.type,
    required this.primaryMuscle,
    this.usesBodyWeight = false,
    this.secondaryMuscles = const [],
    this.instructions = const [],
    this.imagePath,
    this.isCustom = false,
    this.isArchived = false,
    this.pinnedNote,
    this.restSeconds,
  });

  final String id;
  final String name;
  final Equipment equipment;
  final ExerciseType type;

  /// True when the lifter moves their full body weight (pull-up, dip).
  final bool usesBodyWeight;
  final Muscle primaryMuscle;
  final List<Muscle> secondaryMuscles;
  final List<String> instructions;
  final String? imagePath;
  final bool isCustom;
  final bool isArchived;
  final String? pinnedNote;

  /// Null uses the default from settings. Zero turns the timer off.
  final int? restSeconds;

  Exercise copyWith({
    String? id,
    String? name,
    Equipment? equipment,
    ExerciseType? type,
    bool? usesBodyWeight,
    Muscle? primaryMuscle,
    List<Muscle>? secondaryMuscles,
    List<String>? instructions,
    String? Function()? imagePath,
    bool? isCustom,
    bool? isArchived,
    String? Function()? pinnedNote,
    int? Function()? restSeconds,
  }) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    equipment: equipment ?? this.equipment,
    type: type ?? this.type,
    usesBodyWeight: usesBodyWeight ?? this.usesBodyWeight,
    primaryMuscle: primaryMuscle ?? this.primaryMuscle,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
    instructions: instructions ?? this.instructions,
    imagePath: imagePath != null ? imagePath() : this.imagePath,
    isCustom: isCustom ?? this.isCustom,
    isArchived: isArchived ?? this.isArchived,
    pinnedNote: pinnedNote != null ? pinnedNote() : this.pinnedNote,
    restSeconds: restSeconds != null ? restSeconds() : this.restSeconds,
  );

  List<Object?> get _props => [
    id,
    name,
    equipment,
    type,
    usesBodyWeight,
    primaryMuscle,
    imagePath,
    isCustom,
    isArchived,
    pinnedNote,
    restSeconds,
    ...secondaryMuscles,
    ...instructions,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Exercise && _listEquality.equals(_props, other._props);

  @override
  int get hashCode => Object.hashAll(_props);

  @override
  String toString() => 'Exercise($id, $name)';
}

/// The fields a user can edit on a custom exercise.
class ExerciseDraft {
  const ExerciseDraft({
    required this.name,
    required this.equipment,
    required this.type,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    this.instructions = const [],
    this.imagePath,
  });

  factory ExerciseDraft.fromExercise(Exercise e) => ExerciseDraft(
    name: e.name,
    equipment: e.equipment,
    type: e.type,
    primaryMuscle: e.primaryMuscle,
    secondaryMuscles: e.secondaryMuscles,
    instructions: e.instructions,
    imagePath: e.imagePath,
  );

  final String name;
  final Equipment equipment;
  final ExerciseType type;
  final Muscle primaryMuscle;
  final List<Muscle> secondaryMuscles;
  final List<String> instructions;
  final String? imagePath;

  ExerciseDraft copyWith({
    String? name,
    Equipment? equipment,
    ExerciseType? type,
    Muscle? primaryMuscle,
    List<Muscle>? secondaryMuscles,
    List<String>? instructions,
    String? Function()? imagePath,
  }) => ExerciseDraft(
    name: name ?? this.name,
    equipment: equipment ?? this.equipment,
    type: type ?? this.type,
    primaryMuscle: primaryMuscle ?? this.primaryMuscle,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
    instructions: instructions ?? this.instructions,
    imagePath: imagePath != null ? imagePath() : this.imagePath,
  );

  List<Object?> get _props => [
    name,
    equipment,
    type,
    primaryMuscle,
    imagePath,
    secondaryMuscles.length,
    ...secondaryMuscles,
    ...instructions,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExerciseDraft && _listEquality.equals(_props, other._props);

  @override
  int get hashCode => Object.hashAll(_props);
}
