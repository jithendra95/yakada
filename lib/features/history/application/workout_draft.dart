import 'package:flutter/foundation.dart';

import '../../../core/epoch_day.dart';
import '../../../core/ids.dart';
import '../../../domain/domain.dart';

enum DraftError { noSets, startInFuture, invalidSet }

typedef DraftProblem = ({DraftError error, String? setId, SetField? field});

/// An editable copy of a completed workout.
///
/// It notifies listeners about structural changes and when [isDirty] changes.
/// A typed value alone does not notify, so typing rebuilds nothing else.
class WorkoutDraft extends ChangeNotifier {
  WorkoutDraft(this._original)
    : _workout = _original.workout,
      _exercises = [..._original.exercises];

  final WorkoutDetail _original;
  Workout _workout;
  List<WorkoutExercise> _exercises;
  bool _wasDirty = false;
  DraftProblem? _problem;

  Workout get workout => _workout;
  List<WorkoutExercise> get exercises => List.unmodifiable(_exercises);

  /// The problem that the last [validate] call found, until its set changes.
  DraftProblem? get problem => _problem;

  bool _hasSet(String id) =>
      _exercises.any((e) => e.sets.any((s) => s.id == id));

  bool get isDirty =>
      _workout != _original.workout ||
      !listEquals(_exercises, _original.exercises);

  void setTitle(String title) => _header(_workout.copyWith(title: title));

  void setNotes(String notes) =>
      _header(_workout.copyWith(notes: () => notes.isEmpty ? null : notes));

  void setStart(DateTime start) => _header(
    _workout.copyWith(startedAt: start, day: epochDayOf(start)),
    notify: true,
  );

  void setDuration(int seconds) =>
      _header(_workout.copyWith(durationS: seconds), notify: true);

  void setValue(String setId, SetField field, num? value) {
    final hadProblem = _problem?.setId == setId;
    if (hadProblem) _problem = null;
    _updateSet(
      setId,
      (s) => s.copyWith(values: s.values.withField(field, value)),
      notify: hadProblem,
    );
  }

  void setType(String setId, SetType type) =>
      _updateSet(setId, (s) => s.copyWith(type: type), notify: true);

  void setRpe(String setId, double? rpe) =>
      _updateSet(setId, (s) => s.copyWith(rpe: () => rpe), notify: true);

  /// Repeats the values of the last set. New sets count as completed.
  void addSet(String exerciseId) => _updateExercise(exerciseId, (e) {
    final last = e.sets.lastOrNull;
    return e.copyWith(
      sets: [
        ...e.sets,
        WorkoutSet(
          id: newId(),
          type: last?.type ?? SetType.normal,
          values: last?.values ?? const SetValues(),
          isCompleted: true,
        ),
      ],
    );
  });

  /// Returns a function that puts the set back.
  VoidCallback removeSet(String setId) {
    final owner = _exercises.firstWhere(
      (e) => e.sets.any((s) => s.id == setId),
    );
    final index = owner.sets.indexWhere((s) => s.id == setId);
    final removed = owner.sets[index];
    _updateExercise(
      owner.id,
      (e) => e.copyWith(sets: [...e.sets]..removeAt(index)),
    );
    return () => _updateExercise(owner.id, (e) {
      if (e.sets.any((s) => s.id == setId)) return e;
      final set =
          e.exercise.type == owner.exercise.type ? removed : _cleared(removed);
      return e.copyWith(
        sets: [...e.sets]..insert(index.clamp(0, e.sets.length), set),
      );
    });
  }

  void addExercises(List<Exercise> added) {
    _exercises = [
      ..._exercises,
      for (final exercise in added)
        WorkoutExercise(
          id: newId(),
          exercise: exercise,
          sets: [WorkoutSet(id: newId(), isCompleted: true)],
        ),
    ];
    _changed(notify: true);
  }

  /// Keeps the number of sets. Clears the values if the type differs.
  void replaceExercise(String id, Exercise replacement) => _updateExercise(
    id,
    (e) => e.copyWith(
      exercise: replacement,
      sets:
          e.exercise.type == replacement.type
              ? null
              : [for (final s in e.sets) _cleared(s)],
    ),
  );

  /// The new ID gives the row new inputs, which drops their old text.
  static WorkoutSet _cleared(WorkoutSet s) => s.copyWith(
    id: newId(),
    values: const SetValues(),
    targets: const SetTargets(),
    rpe: () => null,
  );

  void removeExercise(String id) {
    _exercises = normaliseSupersets([
      for (final e in _exercises)
        if (e.id != id) e,
    ]);
    _changed(notify: true);
  }

  /// Applies a new order of exercise row IDs.
  void reorder(List<String> ids) {
    final byId = {for (final e in _exercises) e.id: e};
    _exercises = [for (final id in ids) byId[id]!];
    _changed(notify: true);
  }

  void setExerciseNotes(String id, String notes) => _updateExercise(
    id,
    (e) => e.copyWith(notes: () => notes.isEmpty ? null : notes),
    notify: false,
  );

  void leaveSuperset(String id) {
    _exercises = normaliseSupersets([
      for (final e in _exercises)
        e.id == id ? e.copyWith(supersetGroup: () => null) : e,
    ]);
    _changed(notify: true);
  }

  /// Joins the superset of the exercise above, or starts one with it.
  void joinPrevious(String id) {
    final index = _exercises.indexWhere((e) => e.id == id);
    if (index < 1) return;
    final previous = _exercises[index - 1];
    final used = _exercises.map((e) => e.supersetGroup).nonNulls;
    final group =
        previous.supersetGroup ??
        used.fold<int>(-1, (a, b) => a > b ? a : b) + 1;
    _exercises = normaliseSupersets([
      for (final (i, e) in _exercises.indexed)
        i == index || i == index - 1
            ? e.copyWith(supersetGroup: () => group)
            : e,
    ]);
    _changed(notify: true);
  }

  /// Checks the draft before a save. Returns the first problem or null.
  DraftProblem? validate({required DateTime now}) {
    _problem = _findProblem(now);
    notifyListeners();
    return _problem;
  }

  DraftProblem? _findProblem(DateTime now) {
    if (_workout.startedAt.isAfter(now)) {
      return (error: DraftError.startInFuture, setId: null, field: null);
    }
    if (_exercises.every((e) => e.sets.isEmpty)) {
      return (error: DraftError.noSets, setId: null, field: null);
    }
    for (final exercise in _exercises) {
      for (final set in exercise.sets) {
        final field = firstInvalidField(exercise.exercise.type, set.values);
        if (field != null) {
          return (error: DraftError.invalidSet, setId: set.id, field: field);
        }
      }
    }
    return null;
  }

  /// The workout to save. Leaves out exercises without sets, keeps the old
  /// title if the new one is blank, and moves set times with the start.
  WorkoutDetail toDetail() {
    final title = _workout.title.trim();
    final shift = _workout.startedAt.difference(_original.workout.startedAt);
    return _original.copyWith(
      workout: _workout.copyWith(
        title: title.isEmpty ? _original.workout.title : title,
      ),
      exercises: [
        for (final e in _exercises)
          if (e.sets.isNotEmpty)
            e.copyWith(
              sets: [
                for (final s in e.sets)
                  s.copyWith(completedAt: () => s.completedAt?.add(shift)),
              ],
            ),
      ],
    );
  }

  void _header(Workout workout, {bool notify = false}) {
    _workout = workout;
    _changed(notify: notify);
  }

  void _updateExercise(
    String id,
    WorkoutExercise Function(WorkoutExercise) change, {
    bool notify = true,
  }) {
    _exercises = [for (final e in _exercises) e.id == id ? change(e) : e];
    _changed(notify: notify);
  }

  void _updateSet(
    String setId,
    WorkoutSet Function(WorkoutSet) change, {
    required bool notify,
  }) {
    _exercises = [
      for (final e in _exercises)
        e.sets.any((s) => s.id == setId)
            ? e.copyWith(
              sets: [for (final s in e.sets) s.id == setId ? change(s) : s],
            )
            : e,
    ];
    _changed(notify: notify);
  }

  void _changed({required bool notify}) {
    if (_problem?.setId case final id? when !_hasSet(id)) _problem = null;
    final dirty = isDirty;
    if (notify || dirty != _wasDirty) {
      _wasDirty = dirty;
      notifyListeners();
    }
  }
}
