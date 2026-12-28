import 'package:collection/collection.dart';

import 'enums.dart';
import 'exercise.dart';
import 'workout.dart';

class RoutineFolder {
  const RoutineFolder({
    required this.id,
    required this.name,
    this.position = 0,
    this.isExpanded = true,
  });

  final String id;
  final String name;
  final int position;
  final bool isExpanded;

  RoutineFolder copyWith({String? name, int? position, bool? isExpanded}) =>
      RoutineFolder(
        id: id,
        name: name ?? this.name,
        position: position ?? this.position,
        isExpanded: isExpanded ?? this.isExpanded,
      );

  @override
  bool operator ==(Object other) =>
      other is RoutineFolder &&
      other.id == id &&
      other.name == name &&
      other.position == position &&
      other.isExpanded == isExpanded;

  @override
  int get hashCode => Object.hash(id, name, position, isExpanded);
}

class Routine {
  const Routine({
    required this.id,
    required this.name,
    this.folderId,
    this.notes,
    this.position = 0,
  });

  final String id;
  final String? folderId;
  final String name;
  final String? notes;
  final int position;

  Routine copyWith({
    String? id,
    String? Function()? folderId,
    String? name,
    String? Function()? notes,
    int? position,
  }) => Routine(
    id: id ?? this.id,
    folderId: folderId != null ? folderId() : this.folderId,
    name: name ?? this.name,
    notes: notes != null ? notes() : this.notes,
    position: position ?? this.position,
  );

  @override
  bool operator ==(Object other) =>
      other is Routine &&
      other.id == id &&
      other.folderId == folderId &&
      other.name == name &&
      other.notes == notes &&
      other.position == position;

  @override
  int get hashCode => Object.hash(id, folderId, name, notes, position);
}

class RoutineSet {
  const RoutineSet({
    required this.id,
    this.position = 0,
    this.type = SetType.normal,
    this.targets = const SetTargets(),
  });

  final String id;
  final int position;
  final SetType type;
  final SetTargets targets;

  RoutineSet copyWith({
    String? id,
    int? position,
    SetType? type,
    SetTargets? targets,
  }) => RoutineSet(
    id: id ?? this.id,
    position: position ?? this.position,
    type: type ?? this.type,
    targets: targets ?? this.targets,
  );

  @override
  bool operator ==(Object other) =>
      other is RoutineSet &&
      other.id == id &&
      other.position == position &&
      other.type == type &&
      other.targets == targets;

  @override
  int get hashCode => Object.hash(id, position, type, targets);
}

class RoutineExercise {
  const RoutineExercise({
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
  final int? restSeconds;
  final String? notes;
  final List<RoutineSet> sets;

  RoutineExercise copyWith({
    String? id,
    Exercise? exercise,
    int? position,
    int? Function()? supersetGroup,
    int? Function()? restSeconds,
    String? Function()? notes,
    List<RoutineSet>? sets,
  }) => RoutineExercise(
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
      other is RoutineExercise &&
      other.id == id &&
      other.exercise == exercise &&
      other.position == position &&
      other.supersetGroup == supersetGroup &&
      other.restSeconds == restSeconds &&
      other.notes == notes &&
      const ListEquality<RoutineSet>().equals(other.sets, sets);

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

class RoutineDetail {
  const RoutineDetail({required this.routine, this.exercises = const []});

  final Routine routine;
  final List<RoutineExercise> exercises;

  RoutineDetail copyWith({
    Routine? routine,
    List<RoutineExercise>? exercises,
  }) => RoutineDetail(
    routine: routine ?? this.routine,
    exercises: exercises ?? this.exercises,
  );

  @override
  bool operator ==(Object other) =>
      other is RoutineDetail &&
      other.routine == routine &&
      const ListEquality<RoutineExercise>().equals(other.exercises, exercises);

  @override
  int get hashCode => Object.hash(routine, Object.hashAll(exercises));
}

class RoutineSummary {
  const RoutineSummary({
    required this.routine,
    this.exerciseNames = const [],
    this.lastPerformed,
  });

  final Routine routine;
  final List<String> exerciseNames;
  final DateTime? lastPerformed;

  @override
  bool operator ==(Object other) =>
      other is RoutineSummary &&
      other.routine == routine &&
      other.lastPerformed == lastPerformed &&
      const ListEquality<String>().equals(other.exerciseNames, exerciseNames);

  @override
  int get hashCode =>
      Object.hash(routine, lastPerformed, Object.hashAll(exerciseNames));
}
