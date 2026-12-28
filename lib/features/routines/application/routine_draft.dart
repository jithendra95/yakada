import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import '../../../core/ids.dart';
import '../../../domain/domain.dart';

/// The sets of the last session per exercise ID. Empty if the query fails, so
/// the editor then treats each exercise as new.
Future<Map<String, List<WorkoutSet>>> loadLastSessions(
  ActiveWorkoutRepository repository,
  Iterable<String> exerciseIds,
) async {
  try {
    return await repository.previousSets(exerciseIds.toSet().toList());
  } catch (_) {
    return const {};
  }
}

/// The routine in the editor. Listeners hear about structural changes only.
/// Typed values update [detail] silently, because each input owns its text.
class RoutineDraft extends ChangeNotifier {
  /// [done] holds the library IDs of exercises with history.
  RoutineDraft(this._detail, {Iterable<String> done = const []})
    : _done = {...done},
      _original = _clean(_detail),
      _ranges = {
        for (final e in _detail.exercises)
          if (e.sets.any((s) => s.targets.hasRepRange)) e.id,
      };

  final RoutineDetail _original;
  RoutineDetail _detail;

  /// Library IDs of exercises with history. Their sets already have values from
  /// a real session, so an edit changes one set only.
  final Set<String> _done;

  /// Exercises that show two inputs for reps.
  final Set<String> _ranges;
  final ValueNotifier<bool> isDirty = ValueNotifier(false);

  bool _isDisposed = false;

  RoutineDetail get detail => _detail;
  Routine get routine => _detail.routine;
  List<RoutineExercise> get exercises => _detail.exercises;
  bool usesRepRange(String id) => _ranges.contains(id);

  /// The routine to save, with trimmed text and ordered rep ranges.
  RoutineDetail get result => _clean(_detail);

  static RoutineDetail _clean(RoutineDetail d) {
    String? text(String? s) {
      final trimmed = s?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    return RoutineDetail(
      routine: d.routine.copyWith(
        name: d.routine.name.trim(),
        notes: () => text(d.routine.notes),
      ),
      exercises: [
        for (final e in d.exercises)
          e.copyWith(
            notes: () => text(e.notes),
            sets: [
              for (final s in e.sets) s.copyWith(targets: _order(s.targets)),
            ],
          ),
      ],
    );
  }

  /// One bound alone means a fixed target. Swapped bounds are put in order.
  static SetTargets _order(SetTargets t) {
    final a = t.repsMin ?? t.repsMax;
    final b = t.repsMax ?? t.repsMin;
    if (a == null || b == null) return t;
    return t.copyWith(
      repsMin: () => a < b ? a : b,
      repsMax: () => a < b ? b : a,
    );
  }

  void _set(RoutineDetail next, {bool notify = true}) {
    // An "Undo" message can outlive the editor.
    if (_isDisposed) return;
    _detail = next;
    isDirty.value = _clean(next) != _original;
    if (notify) notifyListeners();
  }

  void _setExercises(List<RoutineExercise> next) =>
      _set(_detail.copyWith(exercises: next));

  void _updateExercise(
    String id,
    RoutineExercise Function(RoutineExercise) change, {
    bool notify = true,
  }) => _set(
    _detail.copyWith(
      exercises: [for (final e in exercises) e.id == id ? change(e) : e],
    ),
    notify: notify,
  );

  // Routine

  void setName(String name) => _set(
    _detail.copyWith(routine: routine.copyWith(name: name)),
    notify: false,
  );

  void setNotes(String notes) => _set(
    _detail.copyWith(routine: routine.copyWith(notes: () => notes)),
    notify: false,
  );

  void setFolder(String? id) =>
      _set(_detail.copyWith(routine: routine.copyWith(folderId: () => id)));

  // Exercises

  /// Repeats the [lastSessions] of the exercises, by library ID. An exercise
  /// without one gets three empty sets.
  void addExercises(
    List<Exercise> added, {
    Map<String, List<WorkoutSet>> lastSessions = const {},
  }) => _setExercises([
    ...exercises,
    for (final e in added)
      RoutineExercise(
        id: newId(),
        exercise: e,
        sets:
            _repeat(e, lastSessions[e.id]) ??
            [for (var i = 0; i < 3; i++) RoutineSet(id: newId())],
      ),
  ]);

  /// Null without a session.
  List<RoutineSet>? _repeat(Exercise e, List<WorkoutSet>? session) {
    if (session == null || session.isEmpty) return null;
    _done.add(e.id);
    return [
      for (final s in session)
        RoutineSet(
          id: newId(),
          type: s.type,
          targets: SetTargets.fromValues(s.values),
        ),
    ];
  }

  /// Repeats the [lastSession] of the new exercise. Without one, it keeps the
  /// number and types of sets, and clears the targets if the exercise type
  /// differs, because the same input can mean another thing.
  void replaceExercise(
    String id,
    Exercise by, {
    List<WorkoutSet>? lastSession,
  }) => _updateExercise(id, (e) {
    if (e.exercise.id == by.id) return e.copyWith(exercise: by);
    final repeated = _repeat(by, lastSession);
    // A past session has fixed reps.
    if (repeated != null || !by.type.hasReps) _ranges.remove(id);
    if (repeated != null) return e.copyWith(exercise: by, sets: repeated);
    return e.copyWith(
      exercise: by,
      sets:
          e.exercise.type == by.type
              ? null
              : [for (final s in e.sets) _cleared(s)],
    );
  });

  /// The new ID gives the row new inputs, which drops their old text.
  static RoutineSet _cleared(RoutineSet s) =>
      s.copyWith(id: newId(), targets: const SetTargets());

  void removeExercise(String id) => _setExercises(
    _dissolveSingles([
      for (final e in exercises)
        if (e.id != id) e,
    ]),
  );

  /// Sorts the exercises by [ids], which holds every ID.
  void setOrder(List<String> ids) {
    final byId = {for (final e in exercises) e.id: e};
    _setExercises([for (final id in ids) byId[id]!]);
  }

  void setNote(String id, String note) =>
      _updateExercise(id, (e) => e.copyWith(notes: () => note), notify: false);

  void setRest(String id, int? seconds) =>
      _updateExercise(id, (e) => e.copyWith(restSeconds: () => seconds));

  /// Makes [ids] one superset and moves its members next to each other, below
  /// the first one. Fewer than two members dissolve the group.
  void groupSuperset(Set<String> ids) {
    final used = exercises.map((e) => e.supersetGroup).nonNulls.toSet();
    var group = 0;
    while (used.contains(group)) {
      group++;
    }
    // Members of the old group that are not in [ids] leave it.
    final oldGroups =
        exercises
            .where((e) => ids.contains(e.id))
            .map((e) => e.supersetGroup)
            .nonNulls
            .toSet();
    final members = [
      for (final e in exercises)
        if (ids.contains(e.id)) e.copyWith(supersetGroup: () => group),
    ];
    final next = <RoutineExercise>[];
    for (final e in exercises) {
      if (!ids.contains(e.id)) {
        final leaves = ids.length > 1 && oldGroups.contains(e.supersetGroup);
        next.add(leaves ? e.copyWith(supersetGroup: () => null) : e);
      } else if (e.id == members.first.id) {
        next.addAll(members);
      }
    }
    _setExercises(_dissolveSingles(next));
  }

  void leaveSuperset(String id) => _setExercises(
    _dissolveSingles([
      for (final e in exercises)
        e.id == id ? e.copyWith(supersetGroup: () => null) : e,
    ]),
  );

  static List<RoutineExercise> _dissolveSingles(List<RoutineExercise> all) => [
    for (final e in all)
      e.supersetGroup != null &&
              all.where((o) => o.supersetGroup == e.supersetGroup).length == 1
          ? e.copyWith(supersetGroup: () => null)
          : e,
  ];

  // Sets

  void _updateSets(
    String id,
    List<RoutineSet> Function(List<RoutineSet>) change, {
    bool notify = true,
    bool keepFollowers = false,
  }) {
    if (!keepFollowers) _edited = null;
    _updateExercise(
      id,
      (e) => e.copyWith(sets: change(e.sets)),
      notify: notify,
    );
  }

  /// Copies the nearest set of the same kind. A new set after a warm-up is a
  /// working set, so it copies the working set above.
  void addSet(String id) => _updateSets(id, (sets) {
    final last = sets.lastOrNull?.type;
    final type = last == null || last == SetType.warmup ? SetType.normal : last;
    final source = sets.lastWhereOrNull((s) => sharesValues(s.type, type));
    return [
      ...sets,
      RoutineSet(
        id: newId(),
        type: type,
        targets: source?.targets ?? const SetTargets(),
      ),
    ];
  });

  /// Returns a function that puts the set back with its latest targets.
  VoidCallback removeSet(String id, String setId) {
    final owner = exercises.firstWhere((e) => e.id == id);
    final index = owner.sets.indexWhere((s) => s.id == setId);
    final removed = owner.sets[index];
    _updateSets(id, (sets) => [...sets]..removeAt(index));
    return () => _updateExercise(id, (e) {
      if (e.sets.any((s) => s.id == setId)) return e;
      // A replacement brought its own sets, so the old one has no place.
      if (e.exercise.id != owner.exercise.id && _done.contains(e.exercise.id)) {
        return e;
      }
      final set =
          e.exercise.type == owner.exercise.type ? removed : _cleared(removed);
      return e.copyWith(
        sets: [...e.sets]..insert(index.clamp(0, e.sets.length), set),
      );
    });
  }

  void setType(String id, String setId, SetType type) => _updateSets(
    id,
    (sets) => [
      for (final s in sets) s.id == setId ? s.copyWith(type: type) : s,
    ],
  );

  /// Later sets that follow the input in [_edited]. They stay the same while
  /// the user types, so a value like "10" on the way to "100" captures no set.
  Set<String> _followers = const {};
  (String setId, Object input)? _edited;

  /// Changes one input. If the exercise has no history, later sets of the same
  /// kind follow while their value is empty or equal to the old one.
  void _edit(
    String id,
    String setId,
    Object input, {
    required num? Function(SetTargets) read,
    required SetTargets Function(SetTargets) write,
  }) {
    final RoutineExercise(:exercise, :sets) = exercises.firstWhere(
      (e) => e.id == id,
    );
    final index = sets.indexWhere((s) => s.id == setId);
    final edited = sets[index];
    if (_edited != (setId, input)) {
      final old = read(edited.targets);
      _edited = (setId, input);
      _followers = {
        for (final s in sets.skip(index + 1))
          if (!_done.contains(exercise.id) &&
              sharesValues(s.type, edited.type) &&
              (read(s.targets) == null || read(s.targets) == old))
            s.id,
      };
    }
    // Only a follower needs a rebuild, because the input owns its own text.
    _updateSets(id, notify: sets.any((s) => _followers.contains(s.id)), (sets) {
      return [
        for (final s in sets)
          s.id == setId || _followers.contains(s.id)
              ? s.copyWith(targets: write(s.targets))
              : s,
      ];
    }, keepFollowers: true);
  }

  /// Reps set both bounds, so the target is a fixed number.
  void setValue(String id, String setId, SetField field, num? value) => _edit(
    id,
    setId,
    field,
    read: (t) => t.asValues[field],
    write:
        (t) => switch (field) {
          SetField.weight => t.copyWith(weightKg: () => value?.toDouble()),
          SetField.reps => t.copyWith(
            repsMin: () => value?.toInt(),
            repsMax: () => value?.toInt(),
          ),
          SetField.duration => t.copyWith(durationS: () => value?.toInt()),
          SetField.distance => t.copyWith(distanceM: () => value?.toDouble()),
        },
  );

  void setRepBound(String id, String setId, int? value, {required bool max}) =>
      _edit(
        id,
        setId,
        max ? 'max' : 'min',
        read: (t) => max ? t.repsMax : t.repsMin,
        write:
            (t) =>
                max
                    ? t.copyWith(repsMax: () => value)
                    : t.copyWith(repsMin: () => value),
      );

  /// Switches between fixed reps and a range. The lower bound survives.
  void setRepRange(String id, bool on) {
    on ? _ranges.add(id) : _ranges.remove(id);
    _updateSets(
      id,
      (sets) => [
        for (final s in sets)
          s.copyWith(
            targets: s.targets.copyWith(
              repsMin: () => s.targets.repsMin ?? s.targets.repsMax,
              repsMax:
                  () =>
                      on
                          ? (s.targets.hasRepRange ? s.targets.repsMax : null)
                          : s.targets.repsMin ?? s.targets.repsMax,
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    isDirty.dispose();
    super.dispose();
  }
}
