import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clock.dart';
import '../domain/domain.dart';
import '../services/notifications/local_notification_service.dart';
import '../services/notifications/notification_service.dart';
import '../services/notifications/workout_notification_service.dart';
import 'backup/drift_backup_service.dart';
import 'db/database.dart';
import 'derived/derived_data_service.dart';
import 'import/drift_import_service.dart';
import 'insights/drift_exercise_insights_repository.dart';
import 'repositories/drift_active_workout_repository.dart';
import 'repositories/drift_exercise_repository.dart';
import 'repositories/drift_measurement_repository.dart';
import 'repositories/drift_routine_repository.dart';
import 'repositories/drift_settings_repository.dart';
import 'repositories/drift_workout_repository.dart';
import 'seed/seed_service.dart';
import 'stats/drift_stats_repository.dart';

// Infrastructure

/// `main` and tests override this provider.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('Override databaseProvider.'),
);

final clockProvider = Provider<Clock>((ref) => DateTime.now);

/// Loads a bundled text file. Tests override it.
final assetLoaderProvider = Provider<Future<String> Function(String)>(
  (ref) => rootBundle.loadString,
);

/// Increases when completed workouts or their derived data change. Watch it in
/// every provider that reads completed data.
final historyRevisionProvider = StateProvider<int>((ref) => 0);

void Function() _bumpHistory(Ref ref) =>
    () => ref.read(historyRevisionProvider.notifier).state++;

final derivedDataServiceProvider = Provider<DerivedDataService>((ref) {
  final settings = ref.watch(settingsRepositoryProvider);
  return DerivedDataService(
    ref.watch(databaseProvider),
    includeWarmups: () async => (await settings.load()).includeWarmups,
  );
});

final seedServiceProvider = Provider<SeedService>(
  (ref) => SeedService(
    ref.watch(databaseProvider),
    loadAsset: ref.watch(assetLoaderProvider),
    derived: ref.watch(derivedDataServiceProvider),
    clock: ref.watch(clockProvider),
  ),
);

// Repositories and services

final exerciseRepositoryProvider = Provider<ExerciseRepository>(
  (ref) => DriftExerciseRepository(
    ref.watch(databaseProvider),
    onHistoryChanged: _bumpHistory(ref),
    clock: ref.watch(clockProvider),
  ),
);

final routineRepositoryProvider = Provider<RoutineRepository>(
  (ref) => DriftRoutineRepository(
    ref.watch(databaseProvider),
    loadStarters: ref.watch(seedServiceProvider).loadStarters,
    clock: ref.watch(clockProvider),
  ),
);

final activeWorkoutRepositoryProvider = Provider<ActiveWorkoutRepository>(
  (ref) => DriftActiveWorkoutRepository(
    ref.watch(databaseProvider),
    derived: ref.watch(derivedDataServiceProvider),
    onHistoryChanged: _bumpHistory(ref),
    clock: ref.watch(clockProvider),
  ),
);

final workoutRepositoryProvider = Provider<WorkoutRepository>(
  (ref) => DriftWorkoutRepository(
    ref.watch(databaseProvider),
    derived: ref.watch(derivedDataServiceProvider),
    onHistoryChanged: _bumpHistory(ref),
  ),
);

final exerciseInsightsRepositoryProvider = Provider<ExerciseInsightsRepository>(
  (ref) => DriftExerciseInsightsRepository(
    ref.watch(databaseProvider),
    includeWarmups: ref.watch(settingsProvider.select((s) => s.includeWarmups)),
  ),
);

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => DriftStatsRepository(
    ref.watch(databaseProvider),
    includeWarmups: ref.watch(settingsProvider.select((s) => s.includeWarmups)),
    firstWeekday: ref.watch(settingsProvider.select((s) => s.firstWeekday)),
  ),
);

final measurementRepositoryProvider = Provider<MeasurementRepository>(
  (ref) => DriftMeasurementRepository(
    ref.watch(databaseProvider),
    derived: ref.watch(derivedDataServiceProvider),
    onHistoryChanged: _bumpHistory(ref),
    clock: ref.watch(clockProvider),
  ),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => DriftSettingsRepository(ref.watch(databaseProvider)),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => DriftBackupService(
    ref.watch(databaseProvider),
    derived: ref.watch(derivedDataServiceProvider),
    seed: ref.watch(seedServiceProvider),
    onDataReplaced: () async {
      await ref.read(settingsProvider.notifier).reload();
      _bumpHistory(ref)();
    },
  ),
);

final importServiceProvider = Provider<ImportService>(
  (ref) => DriftImportService(
    ref.watch(databaseProvider),
    derived: ref.watch(derivedDataServiceProvider),
    onHistoryChanged: _bumpHistory(ref),
    clock: ref.watch(clockProvider),
  ),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);

/// `bootstrap` overrides it on Android.
final workoutNotificationServiceProvider = Provider<WorkoutNotificationService>(
  (ref) => const NoWorkoutNotificationService(),
);

// Shared state

/// `main` overrides this provider with the stored settings.
final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  SettingsNotifier([this._initial = const AppSettings()]);

  final AppSettings _initial;

  @override
  AppSettings build() => _initial;

  /// Applies and saves a change. A change of `includeWarmups` also recomputes
  /// all derived data. If that fails, the old settings stay.
  Future<void> update(AppSettings Function(AppSettings) change) async {
    final before = state;
    final after = change(before);
    if (after == before) return;
    state = after;
    final recompute = after.includeWarmups != before.includeWarmups;
    try {
      await ref.read(databaseProvider).transaction(() async {
        await ref.read(settingsRepositoryProvider).save(after);
        if (recompute) {
          await ref.read(derivedDataServiceProvider).recomputeAll();
        }
      });
    } catch (_) {
      if (state == after) state = before;
      rethrow;
    }
    if (recompute) _bumpRevision();
  }

  /// Reads the settings again after the database content was replaced.
  Future<void> reload() async {
    state = await ref.read(settingsRepositoryProvider).load();
  }

  void _bumpRevision() => ref.read(historyRevisionProvider.notifier).state++;
}

/// All exercises except archived ones, sorted by name.
final exercisesProvider = StreamProvider<List<Exercise>>(
  (ref) => ref.watch(exerciseRepositoryProvider).watchAll(),
);

final _allExercisesProvider = StreamProvider<Map<String, Exercise>>(
  (ref) => ref
      .watch(exerciseRepositoryProvider)
      .watchAll(includeArchived: true)
      .map((all) => {for (final e in all) e.id: e}),
);

/// Includes archived exercises. Null while loading or for an unknown ID.
final exerciseByIdProvider = Provider.family<Exercise?, String>(
  (ref, id) =>
      ref.watch(_allExercisesProvider.select((all) => all.valueOrNull?[id])),
);

final foldersProvider = StreamProvider<List<RoutineFolder>>(
  (ref) => ref.watch(routineRepositoryProvider).watchFolders(),
);

final routinesProvider = StreamProvider<List<RoutineSummary>>((ref) {
  ref.watch(historyRevisionProvider);
  return ref.watch(routineRepositoryProvider).watchRoutines();
});

final activeWorkoutIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(activeWorkoutRepositoryProvider).watchActiveId(),
);

final measurementsProvider = StreamProvider<List<MeasurementEntry>>(
  (ref) => ref.watch(measurementRepositoryProvider).watchAll(),
);

final workoutDetailProvider = FutureProvider.autoDispose
    .family<WorkoutDetail?, String>((ref, id) {
      ref.watch(historyRevisionProvider);
      return ref.watch(workoutRepositoryProvider).getDetail(id);
    });
