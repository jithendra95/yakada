import 'package:collection/collection.dart';

import '../../../domain/domain.dart';

const _ids = ListEquality<String>();
const _kinds = SetEquality<RecordKind>();

/// A workout exercise that refers to its sets by ID.
class LiveExercise {
  const LiveExercise({
    required this.id,
    required this.exercise,
    this.supersetGroup,
    this.restSeconds,
    this.notes,
    this.setIds = const [],
  });

  final String id;
  final Exercise exercise;
  final int? supersetGroup;
  final int? restSeconds;
  final String? notes;
  final List<String> setIds;

  LiveExercise copyWith({
    Exercise? exercise,
    int? Function()? supersetGroup,
    int? Function()? restSeconds,
    String? Function()? notes,
    List<String>? setIds,
  }) => LiveExercise(
    id: id,
    exercise: exercise ?? this.exercise,
    supersetGroup: supersetGroup != null ? supersetGroup() : this.supersetGroup,
    restSeconds: restSeconds != null ? restSeconds() : this.restSeconds,
    notes: notes != null ? notes() : this.notes,
    setIds: setIds ?? this.setIds,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LiveExercise &&
          other.id == id &&
          other.exercise == exercise &&
          other.supersetGroup == supersetGroup &&
          other.restSeconds == restSeconds &&
          other.notes == notes &&
          _ids.equals(other.setIds, setIds);

  @override
  int get hashCode => Object.hash(
    id,
    exercise,
    supersetGroup,
    restSeconds,
    notes,
    _ids.hash(setIds),
  );
}

/// What a set row shows, apart from its inputs. A row that watches this does
/// not rebuild on a keystroke, even if its placeholders change.
class LiveSetView {
  const LiveSetView({
    required this.type,
    required this.isCompleted,
    this.number,
    this.rpe,
    this.previous,
    this.medals = const {},
  });

  final SetType type;
  final bool isCompleted;

  /// Rank among the numbered sets. Null for warm-up, drop, and failure sets.
  final int? number;
  final double? rpe;
  final SetValues? previous;
  final Set<RecordKind> medals;

  @override
  bool operator ==(Object other) =>
      other is LiveSetView &&
      other.type == type &&
      other.isCompleted == isCompleted &&
      other.number == number &&
      other.rpe == rpe &&
      other.previous == previous &&
      _kinds.equals(other.medals, medals);

  @override
  int get hashCode => Object.hash(
    type,
    isCompleted,
    number,
    rpe,
    previous,
    _kinds.hash(medals),
  );
}

/// The live workout in memory. Exercises and sets are normalised so that
/// widgets can select one row.
class LiveState {
  LiveState({
    required this.workout,
    this.exerciseOrder = const [],
    this.exercises = const {},
    this.sets = const {},
    this.previous = const {},
    this.medals = const {},
  });

  factory LiveState.fromDetail(
    WorkoutDetail detail, {
    Map<String, List<WorkoutSet>> previous = const {},
  }) => LiveState(
    workout: detail.workout,
    exerciseOrder: [for (final e in detail.exercises) e.id],
    exercises: {
      for (final e in detail.exercises)
        e.id: LiveExercise(
          id: e.id,
          exercise: e.exercise,
          supersetGroup: e.supersetGroup,
          restSeconds: e.restSeconds,
          notes: e.notes,
          setIds: [for (final s in e.sets) s.id],
        ),
    },
    sets: {
      for (final e in detail.exercises)
        for (final s in e.sets) s.id: s,
    },
    previous: previous,
  );

  final Workout workout;
  final List<String> exerciseOrder;
  final Map<String, LiveExercise> exercises;
  final Map<String, WorkoutSet> sets;

  /// Sets of the last session, by library exercise ID.
  final Map<String, List<WorkoutSet>> previous;

  /// Records without baselines, by set ID.
  final Map<String, Set<RecordKind>> medals;

  LiveState copyWith({
    Workout? workout,
    List<String>? exerciseOrder,
    Map<String, LiveExercise>? exercises,
    Map<String, WorkoutSet>? sets,
    Map<String, List<WorkoutSet>>? previous,
    Map<String, Set<RecordKind>>? medals,
  }) => LiveState(
    workout: workout ?? this.workout,
    exerciseOrder: exerciseOrder ?? this.exerciseOrder,
    exercises: exercises ?? this.exercises,
    sets: sets ?? this.sets,
    previous: previous ?? this.previous,
    medals: medals ?? this.medals,
  );

  LiveState withSet(WorkoutSet set) => copyWith(sets: {...sets, set.id: set});

  LiveState withExercise(LiveExercise e) =>
      copyWith(exercises: {...exercises, e.id: e});

  /// The exercise that owns each set.
  late final Map<String, String> ownerOf = {
    for (final e in exercises.values)
      for (final id in e.setIds) id: e.id,
  };

  LiveExercise? exerciseOfSet(String setId) => exercises[ownerOf[setId]];

  /// Exercises in order, in the shape of the domain rules.
  late final List<WorkoutExercise> items = [
    for (final (i, id) in exerciseOrder.indexed)
      if (exercises[id] case final e?)
        WorkoutExercise(
          id: e.id,
          exercise: e.exercise,
          position: i,
          supersetGroup: e.supersetGroup,
          restSeconds: e.restSeconds,
          notes: e.notes,
          sets: setsOf(e.id),
        ),
  ];

  List<WorkoutSet> setsOf(String exerciseId) => [
    for (final (i, id) in (exercises[exerciseId]?.setIds ?? const []).indexed)
      if (sets[id] case final s?) s.copyWith(position: i),
  ];

  late final WorkoutTotals totals = computeTotals(
    items,
    bodyWeightKg: workout.bodyWeightKg,
  );

  late final int completedSets = sets.values.where((s) => s.isCompleted).length;

  int get openSets => sets.length - completedSets;

  WorkoutDetail toDetail() => WorkoutDetail(workout: workout, exercises: items);

  SetValues? previousOf(String setId) {
    final owner = exerciseOfSet(setId);
    final last = previous[owner?.exercise.id];
    if (owner == null || last == null) return null;
    // [previous] joins all items of an exercise, so its cards count as one.
    final sets = [
      for (final id in exerciseOrder)
        if (exercises[id]?.exercise.id == owner.exercise.id) ...setsOf(id),
    ];
    final index = sets.indexWhere((s) => s.id == setId);
    return index < 0 ? null : matchPrevious(sets, index, last)?.values;
  }

  /// Whether the last session of an exercise card has sets of the kind of
  /// [type].
  bool hasHistory(String exerciseId, SetType type) =>
      previous[exercises[exerciseId]?.exercise.id]?.any(
        (s) => sharesValues(s.type, type),
      ) ??
      false;

  final _placeholders = <String, Placeholder>{};

  /// What the empty inputs of a set show. A check accepts these values.
  Placeholder placeholderOf(String setId) {
    if (_placeholders[setId] case final known?) return known;
    final owner = exerciseOfSet(setId);
    if (owner == null) return (values: const SetValues(), showsRepRange: false);
    final card = setsOf(owner.id);
    final resolved = resolvePlaceholders(card, [
      for (final s in card) previousOf(s.id),
    ], lastSession: previous[owner.exercise.id] ?? const []);
    for (final (i, set) in card.indexed) {
      _placeholders[set.id] = (
        values: _onlyFields(owner.exercise.type, resolved[i].values),
        showsRepRange: resolved[i].showsRepRange,
      );
    }
    return _placeholders[setId]!;
  }

  /// Typed values, completed with placeholders.
  SetValues effectiveValues(String setId) {
    final set = sets[setId];
    if (set == null) return const SetValues();
    return _onlyFields(
      exerciseOfSet(setId)?.exercise.type,
      set.values.orElse(placeholderOf(setId).values),
    );
  }

  static SetValues _onlyFields(ExerciseType? type, SetValues values) {
    var result = const SetValues();
    for (final field in type?.fields ?? const <SetField>[]) {
      result = result.withField(field, values[field]);
    }
    return result;
  }

  LiveSetView? viewOf(String setId) {
    final set = sets[setId];
    final owner = exerciseOfSet(setId);
    if (set == null || owner == null) return null;
    final before = owner.setIds.take(owner.setIds.indexOf(setId));
    return LiveSetView(
      type: set.type,
      isCompleted: set.isCompleted,
      rpe: set.rpe,
      number:
          set.type == SetType.normal
              ? before.where((id) => sets[id]?.type == SetType.normal).length +
                  1
              : null,
      previous: previousOf(setId),
      medals: medals[setId] ?? const {},
    );
  }

  /// "A", "B", … by first appearance. Null outside a superset.
  String? supersetLabel(String exerciseId) {
    final group = exercises[exerciseId]?.supersetGroup;
    if (group == null) return null;
    final groups = <int>{
      for (final id in exerciseOrder)
        if (exercises[id]?.supersetGroup case final g?) g,
    };
    return String.fromCharCode(65 + groups.toList().indexOf(group) % 26);
  }

  /// The input after [field] of [setId]: the next field of the set, then the
  /// next open set below. Null at the end.
  ({String setId, SetField field})? nextInput(String setId, SetField field) {
    final owner = exerciseOfSet(setId);
    if (owner == null) return null;
    final fields = owner.exercise.type.fields;
    final next = fields.elementAtOrNull(fields.indexOf(field) + 1);
    if (next != null) return (setId: setId, field: next);
    var passed = false;
    for (final id in exerciseOrder) {
      final e = exercises[id]!;
      for (final candidate in e.setIds) {
        if (passed && sets[candidate]?.isCompleted == false) {
          return (setId: candidate, field: e.exercise.type.fields.first);
        }
        if (candidate == setId) passed = true;
      }
    }
    return null;
  }
}
