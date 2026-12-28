import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/epoch_day.dart';
import '../../../core/ids.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import 'live_events.dart';
import 'live_state.dart';
import 'live_write_queue.dart';
import 'rest_timer_controller.dart';
import 'stopwatch_controller.dart';

/// The active workout, or null without one.
final liveWorkoutProvider =
    AsyncNotifierProvider<LiveWorkoutController, LiveState?>(
      LiveWorkoutController.new,
    );

final liveExerciseProvider = Provider.autoDispose.family<LiveExercise?, String>(
  (ref, id) => ref.watch(
    liveWorkoutProvider.select((s) => s.valueOrNull?.exercises[id]),
  ),
);

final liveSetProvider = Provider.autoDispose.family<LiveSetView?, String>(
  (ref, id) =>
      ref.watch(liveWorkoutProvider.select((s) => s.valueOrNull?.viewOf(id))),
);

enum ToggleStatus { completed, reopened, invalid, ignored }

class ToggleResult {
  const ToggleResult(this.status, {this.invalidField, this.records = const []});

  final ToggleStatus status;

  /// The first field that blocks completion.
  final SetField? invalidField;

  /// Records that this check set. Baselines are left out.
  final List<RecordHit> records;
}

/// What [LiveWorkoutController.undoRemoveSet] needs to bring a set back.
typedef RemovedSet = ({String exerciseId, int index, WorkoutSet set});

/// What past workouts say about the exercises. `bests` has every requested ID.
typedef _References =
    ({
      Map<String, List<WorkoutSet>> previous,
      Map<String, ExerciseBests> bests,
    });

class LiveWorkoutController extends AsyncNotifier<LiveState?> {
  LiveWriteQueue? _queue;
  Map<String, ExerciseBests> _bests = const {};

  /// Current hits by library exercise ID, with baselines.
  Map<String, List<RecordHit>> _hits = {};

  ActiveWorkoutRepository get _repository =>
      ref.read(activeWorkoutRepositoryProvider);
  RestTimerController get _rest => ref.read(restTimerProvider.notifier);
  DateTime get _now => ref.read(clockProvider)();

  /// Null while no workout is loaded, so late calls do nothing.
  LiveState? get _live => _queue == null ? null : state.valueOrNull;

  @override
  Future<LiveState?> build() async {
    final repository = ref.watch(activeWorkoutRepositoryProvider);
    LiveWriteQueue? queue;
    var disposed = false;
    _queue = null;
    ref.onDispose(() {
      disposed = true;
      queue?.drop();
      _queue = null;
    });
    ref.listen(historyRevisionProvider, (_, _) => _refreshReferences());
    ref.listen(
      settingsProvider.select((s) => s.previousMode),
      (_, _) => _refreshReferences(),
    );
    ref.listen(measurementsProvider, (_, _) => _refreshReferences());
    ref.listen(exercisesProvider, (_, next) {
      if (next.valueOrNull case final all?) _updateLibrary(all);
    });
    ref.listen(appLifecycleProvider, (_, next) {
      if (next != AppLifecycleState.resumed) unawaited(flush());
    });

    final id = await ref.watch(activeWorkoutIdProvider.future);
    if (id == null || disposed) return null;
    final detail = await repository.load();
    // Another workout may have become active. Its ID triggers a new build.
    if (detail == null || detail.workout.id != id || disposed) return null;
    final references = await _loadReferences(
      repository,
      detail.workout,
      detail.exercises.map((e) => e.exercise.id),
    );
    if (disposed) return null;

    _bests = references.bests;
    _hits = {};
    ref.read(liveSaveFailedProvider.notifier).state = false;
    _queue =
        queue = LiveWriteQueue(
          repository,
          workoutId: id,
          read: () => state.valueOrNull,
          onStatus:
              (failed) =>
                  ref.read(liveSaveFailedProvider.notifier).state = failed,
        );
    return _evaluateAll(
      LiveState.fromDetail(detail, previous: references.previous),
    );
  }

  void _set(LiveState next) => state = AsyncData(next);

  // References: previous sets, bests, and body weight

  Future<_References> _loadReferences(
    ActiveWorkoutRepository repository,
    Workout workout,
    Iterable<String> exerciseIds,
  ) async {
    final ids = exerciseIds.toSet().toList();
    final sameRoutine =
        ref.read(settingsProvider).previousMode == PreviousMode.sameRoutine;
    return (
      previous: await repository.previousSets(
        ids,
        routineId: sameRoutine ? workout.routineId : null,
      ),
      bests: await repository.bests(ids),
    );
  }

  /// An exercise that was asked for but has no session loses its old sets. They
  /// can stay behind when a card is removed and the previous-values mode
  /// changes.
  static Map<String, List<WorkoutSet>> _mergePrevious(
    LiveState live,
    _References fresh,
  ) => {
    for (final MapEntry(:key, :value) in live.previous.entries)
      if (!fresh.bests.containsKey(key)) key: value,
    ...fresh.previous,
  };

  /// Reads everything again that other screens can change.
  Future<void> _refreshReferences() async {
    final live = _live;
    final queue = _queue;
    if (live == null) return;
    final measurements = ref.read(measurementRepositoryProvider);
    try {
      final references = await _loadReferences(
        _repository,
        live.workout,
        live.exercises.values.map((e) => e.exercise.id),
      );
      final bodyWeight = await measurements.bodyWeightOn(live.workout.day);
      final current = _live;
      if (_queue != queue || current == null) return;
      // Exercises added in the meantime keep their own references.
      _bests = {..._bests, ...references.bests};
      _set(
        _evaluateAll(
          current.copyWith(
            workout: current.workout.copyWith(bodyWeightKg: () => bodyWeight),
            previous: _mergePrevious(current, references),
          ),
        ),
      );
    } catch (_) {
      // The old references still work.
    }
  }

  /// Takes over names, notes, and rest times that changed in the library.
  void _updateLibrary(List<Exercise> all) {
    final live = _live;
    if (live == null) return;
    final byId = {for (final e in all) e.id: e};
    final changed = {
      for (final e in live.exercises.values)
        if (byId[e.exercise.id] case final fresh? when fresh != e.exercise)
          e.id: e.copyWith(exercise: fresh),
    };
    if (changed.isEmpty) return;
    _set(live.copyWith(exercises: {...live.exercises, ...changed}));
  }

  // Records

  LiveState _evaluateAll(LiveState live) {
    var next = live;
    for (final id in {for (final e in live.exercises.values) e.exercise.id}) {
      next = _evaluate(next, id);
    }
    return next;
  }

  /// Updates the medals of one library exercise. It can occur more than once.
  LiveState _evaluate(LiveState live, String exerciseId) {
    final items = live.items.where((e) => e.exercise.id == exerciseId).toList();
    final hits =
        items.isEmpty
            ? const <RecordHit>[]
            : evaluateSession(
              exercise: items.first.exercise,
              sets: [for (final e in items) ...e.sets],
              before: _bests[exerciseId] ?? const ExerciseBests(),
              includeWarmups: ref.read(settingsProvider).includeWarmups,
              bodyWeightKg: live.workout.bodyWeightKg,
            ).hits;
    _hits[exerciseId] = hits;
    final medals = <String, Set<RecordKind>>{};
    for (final hit in _hits.values.expand((h) => h)) {
      if (hit.setId case final id? when !hit.isBaseline) {
        medals.putIfAbsent(id, () => {}).add(hit.kind);
      }
    }
    return live.copyWith(medals: medals);
  }

  LiveState _evaluateSet(LiveState live, String setId) {
    final id = live.exerciseOfSet(setId)?.exercise.id;
    return id == null ? live : _evaluate(live, id);
  }

  // Sets

  void setValue(String setId, SetField field, num? value) {
    final live = _live;
    final set = live?.sets[setId];
    if (live == null || set == null) return;
    final values = set.values.withField(field, value);
    if (values == set.values) return;
    final next = live.withSet(set.copyWith(values: values));
    _set(set.isCompleted ? _evaluateSet(next, setId) : next);
    _queue!.mark(sets: [setId], now: false);
  }

  void setType(String setId, SetType type) {
    final live = _live;
    final set = live?.sets[setId];
    if (live == null || set == null || set.type == type) return;
    _set(_evaluateSet(live.withSet(set.copyWith(type: type)), setId));
    _queue!.mark(sets: [setId]);
  }

  void setRpe(String setId, double? rpe) {
    final live = _live;
    final set = live?.sets[setId];
    if (live == null || set == null || set.rpe == rpe) return;
    _set(live.withSet(set.copyWith(rpe: () => rpe)));
    _queue!.mark(sets: [setId]);
  }

  /// Checks or unchecks a set. Empty inputs take their placeholder values.
  ToggleResult toggleComplete(String setId) {
    if (ref.read(stopwatchProvider)?.setId == setId) stopStopwatch();
    final live = _live;
    final set = live?.sets[setId];
    final owner = live?.exerciseOfSet(setId);
    if (live == null || set == null || owner == null) {
      return const ToggleResult(ToggleStatus.ignored);
    }
    if (set.isCompleted) {
      _reopen(live, [set]);
      return const ToggleResult(ToggleStatus.reopened);
    }

    final values = live.effectiveValues(setId);
    final invalid = firstInvalidField(owner.exercise.type, values);
    if (invalid != null) {
      return ToggleResult(ToggleStatus.invalid, invalidField: invalid);
    }
    final before = _hits[owner.exercise.id] ?? const [];
    final next = _evaluateSet(
      live.withSet(
        set.copyWith(
          values: values,
          isCompleted: true,
          completedAt: () => _now,
        ),
      ),
      setId,
    );
    _set(next);
    _queue!.mark(sets: [setId]);
    _startRest(next, owner, setId);
    return ToggleResult(
      ToggleStatus.completed,
      records: [
        for (final hit in _hits[owner.exercise.id] ?? const <RecordHit>[])
          if (!hit.isBaseline &&
              (hit.setId == setId ||
                  hit.kind.isSessionRecord &&
                      !before.any((b) => b.kind == hit.kind)))
            hit,
      ],
    );
  }

  /// Checks a set that is still open. Unlike [toggleComplete], a repeated call
  /// changes nothing.
  void completeSet(String setId) {
    if (_live?.sets[setId]?.isCompleted == false) toggleComplete(setId);
  }

  void _reopen(LiveState live, List<WorkoutSet> sets) {
    var next = live;
    for (final set in sets) {
      next = _evaluateSet(
        next.withSet(set.copyWith(isCompleted: false, completedAt: () => null)),
        set.id,
      );
      _rest.cancelForSet(set.id);
    }
    _set(next);
    _queue!.mark(sets: [for (final s in sets) s.id]);
  }

  /// Unchecks completed sets that an edit left without a valid value. Returns
  /// how many. Call it when editing ends.
  int reopenInvalid() {
    final live = _live;
    if (live == null) return 0;
    final broken = [
      for (final s in live.sets.values)
        if (s.isCompleted &&
            firstInvalidField(
                  live.exerciseOfSet(s.id)!.exercise.type,
                  s.values,
                ) !=
                null)
          s,
    ];
    if (broken.isNotEmpty) _reopen(live, broken);
    return broken.length;
  }

  void _startRest(LiveState live, LiveExercise owner, String setId) {
    final seconds = restSecondsOf(owner);
    final starts =
        seconds > 0 &&
        shouldStartRest(all: live.items, exerciseId: owner.id, setId: setId);
    if (starts) {
      _rest.start(
        workoutId: live.workout.id,
        workoutExerciseId: owner.id,
        setId: setId,
        seconds: seconds,
      );
    } else {
      // The lifter works again, so an earlier rest is over.
      unawaited(_rest.stop());
    }
  }

  int restSecondsOf(LiveExercise e) => resolveRest(
    workoutExercise: e.restSeconds,
    exercise: e.exercise.restSeconds,
    fallback: ref.read(settingsProvider).defaultRestSeconds,
  );

  void copyPrevious(String setId) {
    final live = _live;
    final set = live?.sets[setId];
    final previous = live?.previousOf(setId);
    if (live == null || set == null || previous == null) return;
    final next = live.withSet(set.copyWith(values: previous));
    _set(set.isCompleted ? _evaluateSet(next, setId) : next);
    _queue!.mark(sets: [setId]);
  }

  /// Adds a normal set. Without history it copies the plan of the working set
  /// above. With history it has no plan, because a copied one would hide the
  /// values of the last session.
  String? addSet(String exerciseId) {
    final live = _live;
    final e = live?.exercises[exerciseId];
    if (live == null || e == null) return null;
    final source =
        live.hasHistory(exerciseId, SetType.normal)
            ? null
            : live
                .setsOf(exerciseId)
                .lastWhereOrNull((s) => sharesValues(s.type, SetType.normal));
    final set = WorkoutSet(
      id: newId(),
      targets: source?.targets ?? const SetTargets(),
    );
    _insertSets(live, e, e.setIds.length, [set]);
    return set.id;
  }

  void _insertSets(
    LiveState live,
    LiveExercise e,
    int index,
    List<WorkoutSet> added,
  ) {
    final ids = [...e.setIds]
      ..insertAll(index.clamp(0, e.setIds.length), added.map((s) => s.id));
    _set(
      _evaluate(
        live.copyWith(
          sets: {...live.sets, for (final s in added) s.id: s},
          exercises: {...live.exercises, e.id: e.copyWith(setIds: ids)},
        ),
        e.exercise.id,
      ),
    );
    _queue!.mark(sets: ids);
  }

  RemovedSet? removeSet(String setId) {
    final live = _live;
    final set = live?.sets[setId];
    final e = live?.exerciseOfSet(setId);
    if (live == null || set == null || e == null) return null;
    final index = e.setIds.indexOf(setId);
    final ids = [...e.setIds]..removeAt(index);
    _set(
      _evaluate(
        live.copyWith(
          sets: {...live.sets}..remove(setId),
          exercises: {...live.exercises, e.id: e.copyWith(setIds: ids)},
        ),
        e.exercise.id,
      ),
    );
    _queue!.mark(sets: ids, deletedSets: [setId]);
    _forgetSets([setId]);
    return (exerciseId: e.id, index: index, set: set);
  }

  void undoRemoveSet(RemovedSet removed) {
    final live = _live;
    final e = live?.exercises[removed.exerciseId];
    if (live == null || e == null || live.sets.containsKey(removed.set.id)) {
      return;
    }
    _insertSets(live, e, removed.index, [removed.set]);
  }

  /// Stops timers that belong to removed sets.
  void _forgetSets(Iterable<String> ids) {
    for (final id in ids) {
      _rest.cancelForSet(id);
      if (ref.read(stopwatchProvider)?.setId == id) {
        ref.read(stopwatchProvider.notifier).stop();
      }
    }
  }

  /// Inserts warm-up sets above the first set that is not a warm-up. The steps
  /// become typed values, because older warm-ups win over a target.
  void insertWarmups(String exerciseId, List<SetValues> steps) {
    final live = _live;
    final e = live?.exercises[exerciseId];
    if (live == null || e == null || steps.isEmpty) return;
    final first = e.setIds.indexWhere(
      (id) => live.sets[id]?.type != SetType.warmup,
    );
    _insertSets(live, e, first < 0 ? e.setIds.length : first, [
      for (final step in steps)
        WorkoutSet(
          id: newId(),
          type: SetType.warmup,
          values: step,
          targets: SetTargets.fromValues(step),
        ),
    ]);
  }

  // Stopwatch

  void startStopwatch(String setId) {
    stopStopwatch();
    final set = _live?.sets[setId];
    if (set == null || set.isCompleted) return;
    ref
        .read(stopwatchProvider.notifier)
        .start(setId, baseSeconds: set.values.durationS ?? 0);
  }

  /// Writes the measured time into its set.
  void stopStopwatch() {
    final result = ref.read(stopwatchProvider.notifier).stop();
    if (result == null || result.seconds == 0) return;
    setValue(result.setId, SetField.duration, result.seconds);
    unawaited(flush());
  }

  // Exercises

  Future<void> addExercises(List<String> exerciseIds) async {
    final live = _live;
    final queue = _queue;
    if (live == null || exerciseIds.isEmpty) return;
    final library = await ref
        .read(exerciseRepositoryProvider)
        .getByIds(exerciseIds);
    final references = await _loadReferences(
      _repository,
      live.workout,
      exerciseIds,
    );
    final current = _live;
    if (_queue != queue || current == null) return;
    final sets = [for (final _ in library) WorkoutSet(id: newId())];
    final added = [
      for (final (i, e) in library.indexed)
        LiveExercise(id: newId(), exercise: e, setIds: [sets[i].id]),
    ];
    _bests = {..._bests, ...references.bests};
    _set(
      current.copyWith(
        exerciseOrder: [...current.exerciseOrder, for (final e in added) e.id],
        exercises: {...current.exercises, for (final e in added) e.id: e},
        sets: {...current.sets, for (final s in sets) s.id: s},
        previous: _mergePrevious(current, references),
      ),
    );
    queue!.mark(
      exercises: [for (final e in added) e.id],
      sets: [for (final s in sets) s.id],
    );
  }

  /// Swaps the exercise and keeps the set count. A different type clears the
  /// values and reopens the sets. The plan of the old exercise goes where the
  /// new one has history.
  Future<void> replaceExercise(String id, String newExerciseId) async {
    final live = _live;
    final queue = _queue;
    if (live == null) return;
    final exercise = await ref
        .read(exerciseRepositoryProvider)
        .getById(newExerciseId);
    if (exercise == null) return;
    final references = await _loadReferences(_repository, live.workout, [
      newExerciseId,
    ]);
    final current = _live;
    final old = current?.exercises[id];
    if (_queue != queue || current == null || old == null) return;
    if (old.exercise.id == newExerciseId) return;
    _bests = {..._bests, ...references.bests};
    var next = current
        .withExercise(old.copyWith(exercise: exercise))
        .copyWith(previous: _mergePrevious(current, references));
    if (exercise.type != old.exercise.type) {
      next = next.copyWith(
        sets: {
          ...next.sets,
          for (final setId in old.setIds)
            setId: WorkoutSet(id: setId, type: current.sets[setId]!.type),
        },
      );
      _forgetSets(old.setIds);
    } else {
      next = next.copyWith(
        sets: {
          ...next.sets,
          for (final set in next.setsOf(id))
            if (next.hasHistory(id, set.type))
              set.id: set.copyWith(targets: const SetTargets()),
        },
      );
    }
    _set(_evaluate(_evaluate(next, old.exercise.id), newExerciseId));
    queue!.mark(exercises: [id], sets: old.setIds);
  }

  void removeExercise(String id) {
    final live = _live;
    final e = live?.exercises[id];
    if (live == null || e == null) return;
    final sets = {...live.sets}..removeWhere((id, _) => e.setIds.contains(id));
    _applyItems(
      live.copyWith(
        exerciseOrder: [...live.exerciseOrder]..remove(id),
        exercises: {...live.exercises}..remove(id),
        sets: sets,
      ),
      evaluate: e.exercise.id,
      deleted: [id],
    );
    if (ref.read(restTimerProvider)?.workoutExerciseId == id) _rest.skip();
    _forgetSets(e.setIds);
  }

  void reorder(List<String> order) {
    final live = _live;
    if (live == null ||
        !const SetEquality<String>().equals(
          order.toSet(),
          live.exerciseOrder.toSet(),
        )) {
      return;
    }
    _applyItems(live.copyWith(exerciseOrder: order));
  }

  /// Puts [id] and [partnerId] in one group. Existing groups merge.
  void groupSuperset(String id, String partnerId) {
    final live = _live;
    final a = live?.exercises[id];
    final b = live?.exercises[partnerId];
    if (live == null || a == null || b == null || id == partnerId) return;
    final used = live.exercises.values.map((e) => e.supersetGroup).nonNulls;
    final group =
        a.supersetGroup ?? b.supersetGroup ?? (used.isEmpty ? 0 : used.max + 1);
    final merged = b.supersetGroup;
    _applyItems(
      live.copyWith(
        exercises: {
          for (final e in live.exercises.values)
            e.id:
                e.id == id ||
                        e.id == partnerId ||
                        merged != null && e.supersetGroup == merged
                    ? e.copyWith(supersetGroup: () => group)
                    : e,
        },
      ),
    );
  }

  void leaveSuperset(String id) {
    final live = _live;
    final e = live?.exercises[id];
    if (live == null || e == null) return;
    _applyItems(live.withExercise(e.copyWith(supersetGroup: () => null)));
  }

  /// Dissolves groups of one, then saves every exercise row.
  void _applyItems(
    LiveState live, {
    String? evaluate,
    List<String> deleted = const [],
  }) {
    var next = live;
    for (final item in normaliseSupersets(live.items)) {
      final e = next.exercises[item.id]!;
      if (e.supersetGroup != item.supersetGroup) {
        next = next.withExercise(
          e.copyWith(supersetGroup: () => item.supersetGroup),
        );
      }
    }
    _set(evaluate == null ? next : _evaluate(next, evaluate));
    _queue!.mark(exercises: next.exerciseOrder, deletedExercises: deleted);
  }

  /// A note for this workout only.
  void setNote(String id, String? note) {
    final live = _live;
    final e = live?.exercises[id];
    if (live == null || e == null) return;
    _set(live.withExercise(e.copyWith(notes: () => _clean(note))));
    _queue!.mark(exercises: [id]);
  }

  /// A note that stays with the exercise in every workout.
  Future<void> setPinnedNote(String id, String? note) async {
    final e = _live?.exercises[id];
    if (e == null) return;
    final text = _clean(note);
    _updateLibrary([e.exercise.copyWith(pinnedNote: () => text)]);
    await ref
        .read(exerciseRepositoryProvider)
        .setPinnedNote(e.exercise.id, text);
  }

  /// Sets the rest time here. Zero is off. It also becomes the exercise's own
  /// duration, unless the routine sets a different one.
  Future<void> setRest(String id, int seconds) async {
    final live = _live;
    final e = live?.exercises[id];
    if (live == null || e == null) return;
    final isDefault =
        e.restSeconds == null || e.restSeconds == e.exercise.restSeconds;
    _set(
      live.withExercise(
        e.copyWith(
          restSeconds: () => seconds,
          // The library stream reports the new default too late for a second
          // change.
          exercise:
              isDefault
                  ? e.exercise.copyWith(restSeconds: () => seconds)
                  : null,
        ),
      ),
    );
    _queue!.mark(exercises: [id]);
    if (!isDefault) return;
    await ref
        .read(exerciseRepositoryProvider)
        .setRestSeconds(e.exercise.id, seconds);
  }

  static String? _clean(String? text) {
    final trimmed = text?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  // Session

  void _setWorkout(Workout Function(Workout w) change, {bool now = true}) {
    final live = _live;
    if (live == null) return;
    _set(live.copyWith(workout: change(live.workout)));
    _queue!.mark(header: true, now: now);
  }

  void setTitle(String title) =>
      _setWorkout((w) => w.copyWith(title: title), now: false);

  void setWorkoutNotes(String notes) =>
      _setWorkout((w) => w.copyWith(notes: () => _clean(notes)), now: false);

  void pause() =>
      _setWorkout((w) => w.copyWith(clock: pauseClock(w.clock, _now)));

  void resume() =>
      _setWorkout((w) => w.copyWith(clock: resumeClock(w.clock, _now)));

  void setElapsedTime(int seconds) =>
      _setWorkout((w) => w.copyWith(clock: setElapsed(w.clock, seconds, _now)));

  /// Moves the start. A start in the future becomes the current time.
  void setStart(DateTime start) {
    final now = _now;
    final value = start.isAfter(now) ? now : start;
    _setWorkout((w) => w.copyWith(startedAt: value, day: epochDayOf(value)));
    // The body weight depends on the day.
    unawaited(_refreshReferences());
  }

  /// Returns false if changes remain unsaved.
  Future<bool> flush() => _queue?.flush() ?? Future.value(true);

  /// Whether the routine still exists and the workout changed its structure.
  Future<bool> routineChanged() async {
    final live = _live;
    final routineId = live?.workout.routineId;
    if (live == null || routineId == null) return false;
    final routine = await ref
        .read(routineRepositoryProvider)
        .getDetail(routineId);
    return routine != null && hasStructuralChange(routine, live.toDetail());
  }

  /// Completes the workout. Throws [StateError] without a completed set or if
  /// the changes cannot be saved. `routineUpdated` is false if only the update
  /// of the routine failed.
  Future<({String workoutId, bool routineUpdated})> finish(
    FinishInput input, {
    bool updateRoutine = false,
  }) async {
    final live = _live;
    if (live == null) throw StateError('No workout is active.');
    final routines = ref.read(routineRepositoryProvider);
    stopStopwatch();
    reopenInvalid();
    if (_live!.completedSets == 0) {
      throw StateError('Complete at least one set before you finish.');
    }
    if (!await flush()) throw StateError('The workout could not be saved.');
    await _rest.stop();
    final id = await _repository.finish(input);
    _queue?.drop();
    _queue = null;
    final routineId = live.workout.routineId;
    var updated = true;
    if (updateRoutine && routineId != null) {
      try {
        await routines.updateFromWorkout(routineId, id);
      } catch (_) {
        updated = false;
      }
    }
    return (workoutId: id, routineUpdated: updated);
  }

  Future<void> discard() async {
    if (_live == null) return;
    await _rest.stop();
    await _repository.discard();
    _queue?.drop();
    _queue = null;
  }
}
