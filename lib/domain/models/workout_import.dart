import 'enums.dart';
import 'workout.dart';

/// An import problem. [message] is ready for the user.
class ImportException implements Exception {
  const ImportException(this.message);

  final String message;

  @override
  String toString() => 'ImportException: $message';
}

/// Several rows with the same problem.
class ImportIssue {
  const ImportIssue(this.reason, {required this.rows, required this.firstLine});

  final String reason;
  final int rows;

  /// The first affected line of the file, counted from 1.
  final int firstLine;

  @override
  bool operator ==(Object other) =>
      other is ImportIssue &&
      other.reason == reason &&
      other.rows == rows &&
      other.firstLine == firstLine;

  @override
  int get hashCode => Object.hash(reason, rows, firstLine);

  @override
  String toString() => 'ImportIssue($reason, $rows, line $firstLine)';
}

class ImportedSet {
  const ImportedSet({
    this.type = SetType.normal,
    this.values = const SetValues(),
    this.rpe,
  });

  final SetType type;
  final SetValues values;
  final double? rpe;
}

/// One block of sets. The same exercise can have several blocks in a workout.
class ImportedExercise {
  const ImportedExercise({
    required this.title,
    this.notes,
    this.supersetGroup,
    required this.sets,
  });

  final String title;
  final String? notes;
  final int? supersetGroup;
  final List<ImportedSet> sets;
}

class ImportedWorkout {
  const ImportedWorkout({
    required this.id,
    required this.title,
    this.notes,
    required this.startedAt,
    this.durationS = 0,
    required this.exercises,
  });

  /// Follows from the source, so the same workout gets the same ID each time.
  final String id;
  final String title;
  final String? notes;
  final DateTime startedAt;
  final int durationS;
  final List<ImportedExercise> exercises;

  int get setCount => exercises.fold(0, (sum, e) => sum + e.sets.length);
}

/// The content of an export file, in canonical units.
class ImportFile {
  const ImportFile({
    required this.workouts,
    this.weightUnit = WeightUnit.kg,
    this.distanceUnit = DistanceUnit.km,
    this.skipped = const [],
    this.warnings = const [],
  });

  final List<ImportedWorkout> workouts;

  /// The units of the file. Text that the import writes uses them.
  final WeightUnit weightUnit;
  final DistanceUnit distanceUnit;

  /// Rows that the import leaves out.
  final List<ImportIssue> skipped;

  /// Rows that the import changes.
  final List<ImportIssue> warnings;
}

/// A custom exercise that the import creates.
class ImportedExerciseDraft {
  const ImportedExerciseDraft({
    required this.id,
    required this.name,
    required this.type,
    required this.equipment,
    required this.primaryMuscle,
  });

  final String id;
  final String name;
  final ExerciseType type;
  final Equipment equipment;
  final Muscle primaryMuscle;
}

/// What an import of [file] would do now.
class ImportPreview {
  const ImportPreview({
    required this.file,
    required this.workouts,
    required this.sets,
    required this.duplicates,
    required this.newExercises,
    required this.setsWithNotes,
    this.from,
    this.to,
  });

  final ImportFile file;

  /// New workouts and their sets.
  final int workouts;
  final int sets;

  /// Workouts that an earlier import added.
  final int duplicates;
  final List<ImportedExerciseDraft> newExercises;

  /// Sets with a value that their exercise type cannot show. The value goes to
  /// the exercise notes.
  final int setsWithNotes;

  /// The first and last start of the new workouts.
  final DateTime? from;
  final DateTime? to;
}
