import 'package:collection/collection.dart';

import '../models/enums.dart';
import '../models/exercise.dart';
import '../models/record.dart';
import '../models/workout.dart';
import 'one_rep_max.dart';
import 'volume.dart';

/// A new value must beat the old one by more than this.
const recordEpsilon = 1e-6;

class ExerciseBests {
  const ExerciseBests([this.values = const {}]);

  final Map<RecordKind, double> values;

  bool get isEmpty => values.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is ExerciseBests &&
      const MapEquality<RecordKind, double>().equals(other.values, values);

  @override
  int get hashCode => const MapEquality<RecordKind, double>().hash(values);
}

class RecordHit {
  const RecordHit({
    required this.kind,
    required this.value,
    required this.isBaseline,
    this.setId,
    this.previous,
  });

  /// Null for session records.
  final String? setId;
  final RecordKind kind;
  final double value;
  final double? previous;
  final bool isBaseline;

  @override
  bool operator ==(Object other) =>
      other is RecordHit &&
      other.setId == setId &&
      other.kind == kind &&
      other.value == value &&
      other.previous == previous &&
      other.isBaseline == isBaseline;

  @override
  int get hashCode => Object.hash(setId, kind, value, previous, isBaseline);

  @override
  String toString() =>
      'RecordHit(${kind.name}=$value on $setId, previous: $previous, '
      'baseline: $isBaseline)';
}

/// Without a body weight, the load of a weighted bodyweight set is unknown.
/// Its added weight alone would make the first logged body weight a record.
bool _hasKnownLoad(Exercise exercise, double? bodyWeightKg) =>
    exercise.type != ExerciseType.weightedBodyweight ||
    !exercise.usesBodyWeight ||
    bodyWeightKg != null;

double? _setValue(
  RecordKind kind,
  Exercise exercise,
  SetValues values,
  double? bodyWeightKg,
) => switch (kind) {
  RecordKind.heaviestWeight => values.weightKg,
  RecordKind.bestE1rm ||
  RecordKind.bestSetVolume ||
  RecordKind
      .bestSessionVolume when !_hasKnownLoad(exercise, bodyWeightKg) => null,
  RecordKind.bestE1rm => epley1Rm(
    effectiveLoadKg(
      type: exercise.type,
      usesBodyWeight: exercise.usesBodyWeight,
      weightKg: values.weightKg,
      bodyWeightKg: bodyWeightKg,
    ),
    values.reps,
  ),
  RecordKind.bestSetVolume || RecordKind.bestSessionVolume => setVolumeKg(
    type: exercise.type,
    usesBodyWeight: exercise.usesBodyWeight,
    values: values,
    bodyWeightKg: bodyWeightKg,
  ),
  RecordKind.mostReps || RecordKind.mostSessionReps => values.reps?.toDouble(),
  RecordKind.longestDuration => values.durationS?.toDouble(),
  RecordKind.longestDistance => values.distanceM,
};

/// Compares the completed [sets] of one session with [before].
///
/// Each kind yields at most one hit per session: the first set that reaches
/// the session's best value. A kind without an earlier value is a baseline.
({List<RecordHit> hits, ExerciseBests after}) evaluateSession({
  required Exercise exercise,
  required List<WorkoutSet> sets,
  required ExerciseBests before,
  required bool includeWarmups,
  double? bodyWeightKg,
}) {
  final counted = [
    for (final s in sets)
      if (s.isCompleted &&
          countsInStats(s.type, includeWarmups: includeWarmups))
        s,
  ];
  final hits = <RecordHit>[];
  final after = {...before.values};

  for (final kind in exercise.type.recordKinds) {
    var best = 0.0;
    String? bestSetId;
    for (final set in counted) {
      final value = _setValue(kind, exercise, set.values, bodyWeightKg);
      if (value == null) continue;
      if (kind.isSessionRecord) {
        best += value;
      } else if (value > best + recordEpsilon) {
        best = value;
        bestSetId = set.id;
      }
    }
    if (best <= recordEpsilon) continue;
    final previous = before.values[kind];
    if (previous != null && best <= previous + recordEpsilon) continue;
    hits.add(
      RecordHit(
        setId: bestSetId,
        kind: kind,
        value: best,
        previous: previous,
        isBaseline: previous == null,
      ),
    );
    after[kind] = best;
  }
  return (hits: hits, after: ExerciseBests(after));
}

/// Rebuilds every record of [e] from its full history.
List<PersonalRecord> replayRecords(
  Exercise e,
  List<ExerciseSession> oldestFirst, {
  required bool includeWarmups,
}) {
  final records = <PersonalRecord>[];
  var bests = const ExerciseBests();
  for (final session in oldestFirst) {
    final result = evaluateSession(
      exercise: e,
      sets: session.sets,
      before: bests,
      includeWarmups: includeWarmups,
      bodyWeightKg: session.bodyWeightKg,
    );
    bests = result.after;
    for (final hit in result.hits) {
      records.add(
        PersonalRecord(
          exerciseId: e.id,
          workoutId: session.workoutId,
          setId: hit.setId,
          kind: hit.kind,
          value: hit.value,
          previousValue: hit.previous,
          isBaseline: hit.isBaseline,
          achievedAt: session.startedAt,
        ),
      );
    }
  }
  return records;
}
