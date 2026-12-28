import 'dart:math';

import 'package:collection/collection.dart';

import '../models/enums.dart';
import '../models/routine.dart';
import '../models/workout.dart';

int elapsedSeconds(SessionClock c, DateTime now) {
  final since = c.runningSince;
  if (since == null) return c.accumulatedS;
  // The device clock can move backwards, so ignore negative runs.
  return c.accumulatedS + max(0, now.difference(since).inSeconds);
}

SessionClock pauseClock(SessionClock c, DateTime now) =>
    c.isRunning ? SessionClock(accumulatedS: elapsedSeconds(c, now)) : c;

SessionClock resumeClock(SessionClock c, DateTime now) =>
    c.isRunning
        ? c
        : SessionClock(accumulatedS: c.accumulatedS, runningSince: now);

/// Sets the elapsed time and keeps the running or paused state.
SessionClock setElapsed(SessionClock c, int seconds, DateTime now) =>
    SessionClock(
      accumulatedS: max(0, seconds),
      runningSince: c.isRunning ? now : null,
    );

/// Sets that hand their values on to each other. Warm-ups ramp up and drop sets
/// go down, so neither feeds a working set.
enum _Kind {
  warmup,
  working,
  drop;

  factory _Kind.of(SetType type) => switch (type) {
    SetType.warmup => warmup,
    SetType.drop => drop,
    SetType.normal || SetType.failure => working,
  };
}

/// Whether a set of type [a] can take its values from a set of type [b].
bool sharesValues(SetType a, SetType b) => _Kind.of(a) == _Kind.of(b);

/// What an empty input shows and what a check accepts.
///
/// `showsRepRange` is true while the reps come from a target range.
typedef Placeholder = ({SetValues values, bool showsRepRange});

/// The placeholders of all [sets] of one exercise card. [previous] holds the
/// matching values of the last session, and [lastSession] all its sets.
///
/// With sets of the same kind in the last session, a value never flows from
/// one set to another. Each field takes the first value it finds:
/// 1. the matching set of the last session
/// 2. the own target
/// 3. the last set of that kind in the last session
///
/// Without such sets, each field takes the first value it finds:
/// 1. the nearest earlier set of the same kind, once a set departed from its
///    target; sets done as planned leave a 100/95/90 plan alone
/// 2. the own target
/// 3. the nearest earlier set of the same kind that has a value
/// 4. the placeholder of the earlier set, or of the working set above for a
///    first drop set
///
/// Warm-up and drop sets change the weight on purpose, so without history
/// their own target always comes first.
List<Placeholder> resolvePlaceholders(
  List<WorkoutSet> sets,
  List<SetValues?> previous, {
  List<WorkoutSet> lastSession = const [],
}) {
  final entered = <_Kind, SetValues>{};
  final departed = <_Kind, SetValues>{};
  final shown = <_Kind, SetValues>{};
  return [
    for (final (i, set) in sets.indexed)
      () {
        final kind = _Kind.of(set.type);
        final inherited = entered[kind] ?? const SetValues();
        final target = set.targets.asValues;
        final change =
            kind == _Kind.working
                ? departed[kind] ?? const SetValues()
                : const SetValues();
        final last =
            lastSession
                .lastWhereOrNull((s) => sharesValues(s.type, set.type))
                ?.values;
        final beforeTarget =
            last == null ? change : previous[i] ?? const SetValues();
        final afterTarget =
            last ??
            inherited.orElse(
              shown[kind] ??
                  (kind == _Kind.drop
                      ? entered[_Kind.working]?.orElse(shown[_Kind.working])
                      : null),
            );
        final values = beforeTarget.orElse(target).orElse(afterTarget);
        entered[kind] = set.values.orElse(inherited);
        departed[kind] = _departures(set.values, target, change);
        shown[kind] = values;
        return (
          values: values,
          showsRepRange: set.targets.hasRepRange && beforeTarget.reps == null,
        );
      }(),
  ];
}

/// The [values] that differ from [target]. After an [earlier] departure, every
/// value counts.
SetValues _departures(SetValues values, SetValues target, SetValues earlier) {
  T? pick<T>(T? value, T? planned, T? before) =>
      before == null && value == planned ? null : value ?? before;
  return SetValues(
    weightKg: pick(values.weightKg, target.weightKg, earlier.weightKg),
    reps: pick(values.reps, target.reps, earlier.reps),
    durationS: pick(values.durationS, target.durationS, earlier.durationS),
    distanceM: pick(values.distanceM, target.distanceM, earlier.distanceM),
  );
}

/// The first field that blocks completion. A weight of zero is valid; reps,
/// time, and distance must be above zero.
SetField? firstInvalidField(ExerciseType t, SetValues v) =>
    t.fields.firstWhereOrNull((field) {
      final value = v[field];
      if (value == null || !value.isFinite) return true;
      return field == SetField.weight ? value < 0 : value <= 0;
    });

/// Finds the previous set with the same type and the same rank in that type.
WorkoutSet? matchPrevious(
  List<WorkoutSet> current,
  int index,
  List<WorkoutSet> previous,
) {
  final type = current[index].type;
  final rank = current.take(index).where((s) => s.type == type).length;
  return previous.where((s) => s.type == type).skip(rank).firstOrNull;
}

/// Superset round of each set. Warm-ups have their own rounds, and a drop set
/// belongs to the round of the set above it.
List<(bool, int)> _rounds(List<WorkoutSet> sets) {
  var warmups = 0;
  var working = 0;
  return [
    for (final s in sets)
      switch (s.type) {
        SetType.warmup => (true, warmups++),
        SetType.drop => (false, max(0, working - 1)),
        _ => (false, working++),
      },
  ];
}

/// Decides if checking [setId] starts the rest timer. [exerciseId] is a
/// [WorkoutExercise.id].
///
/// No rest starts before a drop set. In a superset, rest starts only when no
/// later exercise in the group still has an open set in the same round.
bool shouldStartRest({
  required List<WorkoutExercise> all,
  required String exerciseId,
  required String setId,
}) {
  final exerciseIndex = all.indexWhere((e) => e.id == exerciseId);
  if (exerciseIndex < 0) return false;
  final exercise = all[exerciseIndex];
  final setIndex = exercise.sets.indexWhere((s) => s.id == setId);
  if (setIndex < 0) return false;

  final next = exercise.sets.elementAtOrNull(setIndex + 1);
  if (next != null && next.type == SetType.drop && !next.isCompleted) {
    return false;
  }

  final group = exercise.supersetGroup;
  if (group == null) return true;
  final round = _rounds(exercise.sets)[setIndex];
  for (final other in all.skip(exerciseIndex + 1)) {
    if (other.supersetGroup != group) continue;
    final rounds = _rounds(other.sets);
    for (var i = 0; i < other.sets.length; i++) {
      if (rounds[i] == round && !other.sets[i].isCompleted) return false;
    }
  }
  return true;
}

/// The next exercise in the superset with an open set, wrapping around. Null
/// outside a superset or when the other members are done.
String? nextSupersetExercise(List<WorkoutExercise> all, String exerciseId) {
  final group = all.firstWhereOrNull((e) => e.id == exerciseId)?.supersetGroup;
  if (group == null) return null;
  final members = all.where((e) => e.supersetGroup == group).toList();
  final index = members.indexWhere((e) => e.id == exerciseId);
  for (var step = 1; step < members.length; step++) {
    final candidate = members[(index + step) % members.length];
    if (candidate.sets.any((s) => !s.isCompleted)) return candidate.id;
  }
  return null;
}

/// The set that the lifter probably does next: in a superset the partner's
/// set, then the set below the last checked one, then the next exercise with
/// an open set. Null when all sets are done.
({WorkoutExercise exercise, WorkoutSet set})? nextOpenSet(
  List<WorkoutExercise> all,
) {
  WorkoutSet? last;
  var current = 0;
  for (final (i, e) in all.indexed) {
    for (final s in e.sets) {
      final time = s.completedAt;
      if (!s.isCompleted || time == null) continue;
      if (last == null || !time.isBefore(last.completedAt!)) {
        last = s;
        current = i;
      }
    }
  }
  ({WorkoutExercise exercise, WorkoutSet set})? firstOpen(
    WorkoutExercise e, [
    int from = 0,
  ]) {
    // Nobody warms up after a working set, so open warm-ups were skipped.
    final isWarm = e.sets.any((s) => s.isCompleted && s.type != SetType.warmup);
    final set = e.sets
        .skip(from)
        .firstWhereOrNull(
          (s) => !s.isCompleted && !(isWarm && s.type == SetType.warmup),
        );
    return set == null ? null : (exercise: e, set: set);
  }

  if (last != null) {
    final e = all[current];
    // A drop set belongs to the set above it, so it comes before the partner.
    final below = e.sets.elementAtOrNull(e.sets.indexOf(last) + 1);
    if (below != null && below.type == SetType.drop && !below.isCompleted) {
      return (exercise: e, set: below);
    }
    final partner = nextSupersetExercise(all, e.id);
    final next =
        partner == null
            ? firstOpen(e, e.sets.indexOf(last) + 1) ?? firstOpen(e)
            : firstOpen(all.firstWhere((o) => o.id == partner));
    if (next != null) return next;
  }
  return all.skip(current).map(firstOpen).nonNulls.firstOrNull ??
      all.map(firstOpen).nonNulls.firstOrNull;
}

/// "Set 3 of 4", "Warm-up 1 of 2", "Drop set", or "Failure set". Matches the
/// numbers in the logger.
String setPositionLabel(List<WorkoutSet> sets, String setId) {
  final set = sets.firstWhere((s) => s.id == setId);
  final same = sets.where((s) => s.type == set.type).toList();
  final position = '${same.indexOf(set) + 1} of ${same.length}';
  return switch (set.type) {
    SetType.normal => 'Set $position',
    SetType.warmup => 'Warm-up $position',
    SetType.drop => 'Drop set',
    SetType.failure => 'Failure set',
  };
}

/// Dissolves superset groups with a single member.
List<WorkoutExercise> normaliseSupersets(List<WorkoutExercise> all) {
  final sizes = <int, int>{};
  for (final e in all) {
    final group = e.supersetGroup;
    if (group != null) sizes[group] = (sizes[group] ?? 0) + 1;
  }
  return [
    for (final e in all)
      e.supersetGroup != null && sizes[e.supersetGroup] == 1
          ? e.copyWith(supersetGroup: () => null)
          : e,
  ];
}

/// The rest duration in seconds. Zero means off.
int resolveRest({int? workoutExercise, int? exercise, required int fallback}) =>
    workoutExercise ?? exercise ?? fallback;

/// Renumbers groups by first appearance, so group numbers alone never differ.
List<int?> _supersetPattern(Iterable<int?> groups) {
  final ids = <int, int>{};
  return [
    for (final g in groups)
      g == null ? null : ids.putIfAbsent(g, () => ids.length),
  ];
}

/// Compares exercises, order, superset grouping, and set types. Weights, reps,
/// rest, and notes do not count as structure.
bool hasStructuralChange(RoutineDetail r, WorkoutDetail w) {
  if (r.exercises.length != w.exercises.length) return true;
  const types = ListEquality<SetType>();
  for (final (i, planned) in r.exercises.indexed) {
    final done = w.exercises[i];
    if (planned.exercise.id != done.exercise.id) return true;
    if (!types.equals(
      [for (final s in planned.sets) s.type],
      [for (final s in done.sets) s.type],
    )) {
      return true;
    }
  }
  return !const ListEquality<int?>().equals(
    _supersetPattern(r.exercises.map((e) => e.supersetGroup)),
    _supersetPattern(w.exercises.map((e) => e.supersetGroup)),
  );
}

String defaultTitle(DateTime localStart, {String? routineName}) {
  final name = routineName?.trim() ?? '';
  if (name.isNotEmpty) return name;
  return switch (localStart.hour) {
    >= 5 && < 12 => 'Morning workout',
    >= 12 && < 17 => 'Afternoon workout',
    >= 17 && < 22 => 'Evening workout',
    _ => 'Night workout',
  };
}
