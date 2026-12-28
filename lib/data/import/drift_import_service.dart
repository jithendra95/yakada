import 'dart:isolate';

import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../core/epoch_day.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import '../repositories/drift_exercise_repository.dart';
import '../repositories/mappers.dart';
import 'hevy_exercises.dart';
import 'hevy_parser.dart';

class DriftImportService implements ImportService {
  DriftImportService(
    this._db, {
    required DerivedDataService derived,
    required void Function() onHistoryChanged,
    Clock clock = DateTime.now,
  }) : _derived = derived,
       _onHistoryChanged = onHistoryChanged,
       _clock = clock;

  final AppDatabase _db;
  final DerivedDataService _derived;
  final void Function() _onHistoryChanged;
  final Clock _clock;

  /// Workouts per batch. The UI can draw a frame between two batches.
  static const _batchSize = 50;

  @override
  Future<ImportPreview> previewHevy(String csv) async {
    // A large file takes long enough to drop frames, so it leaves the UI
    // isolate.
    final file =
        csv.length > 200000
            ? await Isolate.run(() => parseHevyCsv(csv))
            : parseHevyCsv(csv);
    return (await _plan(file)).preview;
  }

  @override
  Future<ImportPreview> importFile(ImportFile file) async {
    final preview = await _db.transaction(() async {
      final active =
          await (_db.select(_db.workouts)
            ..where((t) => t.status.equals(statusActive))).get();
      if (active.isNotEmpty) {
        throw const ImportException(
          'Finish or discard the workout in progress first.',
        );
      }
      // The data can differ from the time of the preview.
      final plan = await _plan(file);
      if (plan.workouts.isEmpty) return plan.preview;
      await _insertExercises(plan.preview.newExercises);
      for (var i = 0; i < plan.workouts.length; i += _batchSize) {
        await _insertWorkouts(plan.workouts.skip(i).take(_batchSize), plan);
      }
      await _derived.recomputeWorkouts({for (final w in plan.workouts) w.id});
      return plan.preview;
    });
    if (preview.workouts > 0) _onHistoryChanged();
    return preview;
  }

  Future<_Plan> _plan(ImportFile file) async {
    final ids = _db.selectOnly(_db.workouts)..addColumns([_db.workouts.id]);
    final existing = {
      for (final row in await ids.get()) row.read(_db.workouts.id)!,
    };
    final workouts = _newWorkouts(file.workouts, existing);

    final exerciseIds = await _db.select(_db.exercises).map((e) => e.id).get();
    final library = await loadExercises(_db, exerciseIds);
    // The whole file decides, so a second import finds the same exercises.
    final targets = matchExercises(file, library.values.toList());

    final keys = <String>{};
    var sets = 0;
    var setsWithNotes = 0;
    DateTime? from;
    DateTime? to;
    for (final workout in workouts) {
      final start = workout.startedAt;
      if (from == null || start.isBefore(from)) from = start;
      if (to == null || start.isAfter(to)) to = start;
      sets += workout.setCount;
      for (final item in workout.exercises) {
        final key = exerciseKey(item.title);
        keys.add(key);
        final type = targets[key]!.exercise.type;
        setsWithNotes +=
            item.sets.where((s) => hiddenValues(s, type, file) != null).length;
      }
    }
    return _Plan(
      workouts: workouts,
      targets: targets,
      preview: ImportPreview(
        file: file,
        workouts: workouts.length,
        sets: sets,
        duplicates: file.workouts.length - workouts.length,
        newExercises: [
          for (final key in keys)
            if (targets[key]! case ExerciseTarget(:final exercise, isNew: true))
              ImportedExerciseDraft(
                id: exercise.id,
                name: exercise.name,
                type: exercise.type,
                equipment: exercise.equipment,
                primaryMuscle: exercise.primaryMuscle,
              ),
        ],
        setsWithNotes: setsWithNotes,
        from: from,
        to: to,
      ),
    );
  }

  /// Leaves out workouts with a known ID. A stored workout from the same
  /// minute that the file does not hold is one that got a new title in Hevy.
  static List<ImportedWorkout> _newWorkouts(
    List<ImportedWorkout> all,
    Set<String> existing,
  ) {
    final inFile = {for (final w in all) w.id};
    String minuteOf(String id) => id.substring(0, id.lastIndexOf('_'));
    final renamed = <String, int>{};
    for (final id in existing) {
      if (!id.startsWith(hevyIdPrefix) || inFile.contains(id)) continue;
      renamed.update(minuteOf(id), (n) => n + 1, ifAbsent: () => 1);
    }
    final result = <ImportedWorkout>[];
    for (final workout in all) {
      if (existing.contains(workout.id)) continue;
      final minute = minuteOf(workout.id);
      final left = renamed[minute] ?? 0;
      if (left > 0) {
        renamed[minute] = left - 1;
      } else {
        result.add(workout);
      }
    }
    return result;
  }

  Future<void> _insertExercises(List<ImportedExerciseDraft> drafts) =>
      _db.batch((batch) {
        final now = toMillis(_clock());
        for (final draft in drafts) {
          batch.insert(
            _db.exercises,
            ExercisesCompanion.insert(
              id: draft.id,
              name: draft.name,
              equipment: draft.equipment,
              type: draft.type,
              isCustom: const Value(true),
              createdAt: now,
            ),
          );
          batch.insertAll(
            _db.exerciseMuscles,
            muscleRows(draft.id, draft.primaryMuscle, const []),
          );
        }
      });

  Future<void> _insertWorkouts(Iterable<ImportedWorkout> workouts, _Plan plan) {
    final file = plan.preview.file;
    return _db.batch((batch) {
      for (final workout in workouts) {
        batch.insert(
          _db.workouts,
          WorkoutsCompanion.insert(
            id: workout.id,
            status: statusCompleted,
            title: workout.title,
            notes: Value(workout.notes),
            startedAt: toMillis(workout.startedAt),
            day: epochDayOf(workout.startedAt),
            clockAccumulatedS: Value(workout.durationS),
            durationS: Value(workout.durationS),
          ),
        );
        final items = normaliseSupersets([
          for (final (i, item) in workout.exercises.indexed)
            _toWorkoutExercise(
              item,
              id: '${workout.id}_$i',
              position: i,
              exercise: plan.targets[exerciseKey(item.title)]!.exercise,
              file: file,
            ),
        ]);
        batch.insertAll(_db.workoutExercises, [
          for (final item in items) workoutExerciseToRow(item, workout.id),
        ]);
        batch.insertAll(_db.workoutSets, [
          for (final item in items)
            for (final set in item.sets) workoutSetToRow(set, item.id),
        ]);
      }
    });
  }

  static WorkoutExercise _toWorkoutExercise(
    ImportedExercise item, {
    required String id,
    required int position,
    required Exercise exercise,
    required ImportFile file,
  }) {
    final type = exercise.type;
    final notes = [
      if (item.notes case final notes?) notes,
      for (final (i, set) in item.sets.indexed)
        if (hiddenValues(set, type, file) case final values?)
          'Set ${i + 1}: $values',
    ];
    SetValues shown(SetValues values) {
      var result = const SetValues();
      for (final field in type.fields) {
        result = result.withField(field, values[field]);
      }
      return result;
    }

    return WorkoutExercise(
      id: id,
      exercise: exercise,
      position: position,
      supersetGroup: item.supersetGroup,
      notes: notes.isEmpty ? null : notes.join('\n'),
      sets: [
        for (final (i, set) in item.sets.indexed)
          WorkoutSet(
            id: '${id}_$i',
            position: i,
            type: set.type,
            values: shown(set.values),
            rpe: type.allowsRpe ? set.rpe : null,
            isCompleted: true,
          ),
      ],
    );
  }
}

class _Plan {
  const _Plan({
    required this.workouts,
    required this.targets,
    required this.preview,
  });

  final List<ImportedWorkout> workouts;
  final Map<String, ExerciseTarget> targets;
  final ImportPreview preview;
}

/// The values of [set] that an exercise of [type] cannot show, as text in the
/// units of the file. Null if it shows all of them.
String? hiddenValues(ImportedSet set, ExerciseType type, ImportFile file) {
  final values = set.values;
  final texts = [
    for (final field in SetField.values)
      if (!type.fields.contains(field) && (values[field] ?? 0) != 0)
        switch (field) {
          SetField.weight =>
            '${formatDecimal(weightToDisplay(values.weightKg!, file.weightUnit))} '
                '${file.weightUnit.name}',
          SetField.reps => '${values.reps} reps',
          SetField.duration => formatDuration(values.durationS!),
          SetField.distance =>
            '${formatDecimal(distanceToDisplay(values.distanceM!, file.distanceUnit), maxDecimals: 3)} '
                '${file.distanceUnit.name}',
        },
    if (!type.allowsRpe && set.rpe != null) 'RPE ${formatDecimal(set.rpe!)}',
  ];
  return texts.isEmpty ? null : texts.join(', ');
}
