import '../logic/records.dart';
import '../models/models.dart';

abstract interface class ExerciseRepository {
  Stream<List<Exercise>> watchAll({bool includeArchived = false});
  Future<Exercise?> getById(String id);

  /// Returns exercises in the order of [ids] and skips unknown IDs.
  Future<List<Exercise>> getByIds(List<String> ids);

  /// The most recently trained exercises, newest first.
  Future<List<String>> recentIds({int limit = 10});
  Future<String> createCustom(ExerciseDraft draft);

  /// Throws [StateError] if the type changes or the exercise is built in.
  Future<void> updateCustom(String id, ExerciseDraft draft);

  /// Copies any exercise into a new custom exercise and returns its ID.
  Future<String> duplicate(String id);

  /// Hides a custom exercise and keeps its history. Throws [StateError] for
  /// built-in exercises.
  Future<void> archive(String id);
  Future<void> setPinnedNote(String id, String? note);

  /// Null uses the default from settings. Zero turns the timer off.
  Future<void> setRestSeconds(String id, int? seconds);
}

abstract interface class RoutineRepository {
  Stream<List<RoutineFolder>> watchFolders();

  /// `lastPerformed` is read once per emission. The provider resubscribes when
  /// history changes.
  Stream<List<RoutineSummary>> watchRoutines();
  Future<RoutineDetail?> getDetail(String id);

  /// Inserts or updates the routine and replaces its children. List order sets
  /// every position. Empty IDs get new values. A new routine goes to the end of
  /// its folder.
  Future<String> save(RoutineDetail detail);
  Future<String> duplicate(String id);
  Future<void> delete(String id);

  /// Moves a routine to [position] within [folderId]. Null means no folder.
  Future<void> moveRoutine(
    String id, {
    String? folderId,
    required int position,
  });
  Future<String> createFolder(String name);
  Future<void> renameFolder(String id, String name);
  Future<void> setFolderExpanded(String id, bool expanded);
  Future<void> reorderFolders(List<String> ids);

  /// Keeps the routines and moves them out of the folder.
  Future<void> deleteFolder(String id);

  /// Builds an unsaved routine with new IDs from a workout.
  Future<RoutineDetail> draftFromWorkout(String workoutId);

  /// Replaces the exercises and sets of a routine with those of a workout. Rep
  /// ranges and notes stay for exercises that remain.
  Future<void> updateFromWorkout(String routineId, String workoutId);

  /// Unsaved templates. Each call returns new IDs, so [save] always inserts.
  Future<List<RoutineDetail>> starterTemplates();
}

abstract interface class ActiveWorkoutRepository {
  /// Emits only when the active workout changes.
  Stream<String?> watchActiveId();
  Future<WorkoutDetail?> load();

  /// All starts throw [ActiveWorkoutExists] while a workout is active.
  Future<String> startEmpty();
  Future<String> startFromRoutine(String routineId);
  Future<String> startFromWorkout(String workoutId);
  Future<void> saveHeader(Workout w);

  /// Writes exercise rows only, not their sets.
  Future<void> upsertExercises(List<WorkoutExercise> items);
  Future<void> upsertSets(Map<String, List<WorkoutSet>> byWorkoutExerciseId);
  Future<void> deleteExercises(List<String> ids);
  Future<void> deleteSets(List<String> ids);

  /// Completed sets of the last session per exercise ID. With [routineId], only
  /// sessions of that routine count. Exercises without a session are absent.
  Future<Map<String, List<WorkoutSet>>> previousSets(
    List<String> exerciseIds, {
    String? routineId,
  });

  /// Current bests per exercise ID. Every requested ID has an entry.
  Future<Map<String, ExerciseBests>> bests(List<String> exerciseIds);
  Future<RestTimerState?> loadRestTimer();

  /// Null clears the timer.
  Future<void> saveRestTimer(RestTimerState? state);

  /// Drops unchecked sets and empty exercises, then completes the workout and
  /// returns its ID. Throws [StateError] without a completed set.
  Future<String> finish(FinishInput input);
  Future<void> discard();
}

/// Reads and edits completed workouts only.
abstract interface class WorkoutRepository {
  /// Newest first. Pass the last item of a page as [before] for the next one.
  Future<List<WorkoutSummary>> page({
    ({DateTime startedAt, String id})? before,
    int limit = 30,
  });
  Future<WorkoutDetail?> getDetail(String id);

  /// Replaces the workout with [detail] and recomputes totals and records. List
  /// order sets every position. The day comes from `startedAt`.
  Future<void> saveEdited(WorkoutDetail detail);
  Future<void> delete(String id);
  Future<int> count();

  /// Epoch days with a workout. Both bounds are inclusive.
  Future<Set<int>> trainedDays({int? fromDay, int? toDay});
  Future<List<WorkoutSummary>> onDay(int day);
}

abstract interface class ExerciseInsightsRepository {
  /// Newest first.
  Future<List<ExerciseSession>> history(
    String exerciseId, {
    DateTime? before,
    int limit = 20,
  });

  /// Oldest first.
  Future<List<ChartPoint>> series(
    String exerciseId,
    ExerciseMetric metric, {
    int? fromDay,
  });
  Future<List<PersonalRecord>> currentRecords(String exerciseId);
  Future<List<({int reps, double weightKg, DateTime date, String workoutId})>>
  bestWeightByReps(String exerciseId);
  Future<List<ChartPoint>> routineVolume(String routineId, {int limit = 20});
}

/// Day ranges are inclusive epoch days. `bucketStart` is an epoch day.
abstract interface class StatsRepository {
  Future<PeriodTotals> totals({int? fromDay, int? toDay});
  Future<List<({int bucketStart, PeriodTotals totals})>> series(
    StatsBucket b, {
    int? fromDay,
    int? toDay,
  });
  Future<Map<Muscle, double>> setsPerMuscle({int? fromDay, int? toDay});
  Future<List<({int bucketStart, Map<Muscle, double> sets})>> muscleSeries(
    StatsBucket b, {
    int? fromDay,
  });
  Future<List<({Exercise exercise, int workouts, int sets})>> topExercises({
    int? fromDay,
    int limit = 20,
  });
}

abstract interface class MeasurementRepository {
  /// Newest first.
  Stream<List<MeasurementEntry>> watchAll();
  Future<MeasurementEntry?> getDay(int day);

  /// Replaces the entry of that day.
  Future<void> save(MeasurementEntry entry);
  Future<void> delete(int day);

  /// The latest body weight on or before [day].
  Future<double?> bodyWeightOn(int day);
}

abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

abstract interface class BackupService {
  Future<String> exportJson();

  /// Validates everything first, then replaces all data in one transaction.
  Future<void> restoreJson(String json);
  Future<String> workoutsCsv();
  Future<String> measurementsCsv();

  /// Deletes everything, then adds the built-in exercises again.
  Future<void> deleteAllData();
}

/// Adds workouts from the export of another app. Existing data stays.
abstract interface class ImportService {
  /// Reads a Hevy CSV export and compares it with the stored data. Writes
  /// nothing. Throws [ImportException] for other files.
  Future<ImportPreview> previewHevy(String csv);

  /// Writes everything in one transaction and returns what it added. Skips
  /// workouts that are already present. Throws [ImportException] while a
  /// workout is active.
  Future<ImportPreview> importFile(ImportFile file);
}
