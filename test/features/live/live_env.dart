import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/data/repositories/drift_active_workout_repository.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/live_events.dart';
import 'package:yakada/features/live/application/live_state.dart';
import 'package:yakada/features/live/application/live_workout_controller.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';

import '../../helpers/test_env.dart';

/// Counts writes and fails on demand.
class SpyRepository implements ActiveWorkoutRepository {
  SpyRepository(this._inner);

  final ActiveWorkoutRepository _inner;

  /// Every set that was written, in order.
  final List<WorkoutSet> writtenSets = [];
  int setWrites = 0;

  /// The next [failures] writes of sets throw.
  int failures = 0;

  @override
  Future<void> upsertSets(Map<String, List<WorkoutSet>> sets) async {
    setWrites++;
    if (failures > 0) {
      failures--;
      throw StateError('Disk full');
    }
    await _inner.upsertSets(sets);
    writtenSets.addAll(sets.values.expand((s) => s));
  }

  @override
  Stream<String?> watchActiveId() => _inner.watchActiveId();
  @override
  Future<WorkoutDetail?> load() => _inner.load();
  @override
  Future<String> startEmpty() => _inner.startEmpty();
  @override
  Future<String> startFromRoutine(String id) => _inner.startFromRoutine(id);
  @override
  Future<String> startFromWorkout(String id) => _inner.startFromWorkout(id);
  @override
  Future<void> saveHeader(Workout w) => _inner.saveHeader(w);
  @override
  Future<void> upsertExercises(List<WorkoutExercise> items) =>
      _inner.upsertExercises(items);
  @override
  Future<void> deleteExercises(List<String> ids) => _inner.deleteExercises(ids);
  @override
  Future<void> deleteSets(List<String> ids) => _inner.deleteSets(ids);
  @override
  Future<Map<String, List<WorkoutSet>>> previousSets(
    List<String> ids, {
    String? routineId,
  }) => _inner.previousSets(ids, routineId: routineId);
  @override
  Future<Map<String, ExerciseBests>> bests(List<String> ids) =>
      _inner.bests(ids);
  @override
  Future<RestTimerState?> loadRestTimer() => _inner.loadRestTimer();
  @override
  Future<void> saveRestTimer(RestTimerState? state) =>
      _inner.saveRestTimer(state);
  @override
  Future<String> finish(FinishInput input) => _inner.finish(input);
  @override
  Future<void> discard() => _inner.discard();
}

class FakeLifecycle extends AppLifecycleNotifier {
  @override
  AppLifecycleState build() => AppLifecycleState.resumed;

  void set(AppLifecycleState value) => state = value;
}

Future<TestEnv> createLiveEnv({
  AppSettings settings = const AppSettings(),
  AppDatabase? database,
  List<Override> overrides = const [],
}) => TestEnv.create(
  settings: settings,
  database: database,
  overrides: [
    ...overrides,
    appLifecycleProvider.overrideWith(FakeLifecycle.new),
    activeWorkoutRepositoryProvider.overrideWith(
      (ref) => SpyRepository(
        DriftActiveWorkoutRepository(
          ref.watch(databaseProvider),
          derived: ref.watch(derivedDataServiceProvider),
          onHistoryChanged:
              () => ref.read(historyRevisionProvider.notifier).state++,
          clock: ref.watch(clockProvider),
        ),
      ),
    ),
  ],
);

extension LiveEnv on TestEnv {
  SpyRepository get spy => active as SpyRepository;
  LiveWorkoutController get live =>
      container.read(liveWorkoutProvider.notifier);
  RestTimerController get rest => container.read(restTimerProvider.notifier);
  RestTimerState? get restState => container.read(restTimerProvider);
  LiveState get state => container.read(liveWorkoutProvider).valueOrNull!;
  FakeLifecycle get lifecycle =>
      container.read(appLifecycleProvider.notifier) as FakeLifecycle;

  /// Loads the active workout and keeps its providers alive.
  Future<LiveState?> open() async {
    container.listen(liveWorkoutProvider, (_, _) {});
    container.listen(restTimerProvider, (_, _) {});
    final live = await run(container.read(liveWorkoutProvider.future));
    await settle();
    return live;
  }

  /// Starts an empty workout with one set for each exercise.
  Future<LiveState> openWith(List<Exercise> exercises) async {
    await active.startEmpty();
    await open();
    await run(live.addExercises([for (final e in exercises) e.id]));
    await run(live.flush());
    return state;
  }

  /// Lets queued writes and streams finish without moving time.
  Future<void> settle() async {
    final binding = TestWidgetsFlutterBinding.instance;
    for (var i = 0; i < 10; i++) {
      // Inside `testWidgets` only a pump runs zero-length timers.
      await (binding.inTest ? binding.pump(Duration.zero) : pumpEventQueue());
    }
  }

  /// Awaits [future] while time-independent events run.
  Future<T> run<T>(Future<T> future) async {
    var isDone = false;
    unawaited(
      future.whenComplete(() => isDone = true).then((_) {}, onError: (_) {}),
    );
    for (var i = 0; i < 20 && !isDone; i++) {
      await settle();
    }
    expect(isDone, isTrue, reason: 'The future does not complete.');
    return future;
  }

  /// The ID of set [set] of exercise [exercise], by position.
  String setId(int exercise, [int set = 0]) =>
      state.exercises[state.exerciseOrder[exercise]]!.setIds[set];

  void type(String setId, {double? kg, int? reps, int? seconds}) {
    if (kg != null) live.setValue(setId, SetField.weight, kg);
    if (reps != null) live.setValue(setId, SetField.reps, reps);
    if (seconds != null) live.setValue(setId, SetField.duration, seconds);
  }

  Future<WorkoutSet> storedSet(String id) async => (await active.load())!
      .exercises
      .expand((e) => e.sets)
      .singleWhere((s) => s.id == id);
}
