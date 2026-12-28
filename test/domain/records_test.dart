import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';

void main() {
  ({List<RecordHit> hits, ExerciseBests after}) evaluate(
    Exercise exercise,
    List<WorkoutSet> sets, {
    Map<RecordKind, double> before = const {},
    bool includeWarmups = false,
    double? bodyWeight,
  }) => evaluateSession(
    exercise: exercise,
    sets: sets,
    before: ExerciseBests(before),
    includeWarmups: includeWarmups,
    bodyWeightKg: bodyWeight,
  );

  RecordHit? hit(List<RecordHit> hits, RecordKind kind) =>
      hits.where((h) => h.kind == kind).firstOrNull;

  const benchBests = {
    RecordKind.heaviestWeight: 100.0,
    RecordKind.bestE1rm: 116.0,
    RecordKind.bestSetVolume: 500.0,
    RecordKind.bestSessionVolume: 1500.0,
  };

  test('a first performance sets baselines for every kind', () {
    final result = evaluate(bench, [makeSet(id: 'a', kg: 100, reps: 5)]);
    expect(result.hits.map((h) => h.kind), ExerciseType.weightReps.recordKinds);
    expect(
      result.hits.every((h) => h.isBaseline && h.previous == null),
      isTrue,
    );
    expect(result.after.values[RecordKind.heaviestWeight], 100);
  });

  test('a higher value is a record with the previous value', () {
    final result = evaluate(bench, [
      makeSet(id: 'a', kg: 102.5, reps: 1),
    ], before: benchBests);
    expect(result.hits, [
      const RecordHit(
        setId: 'a',
        kind: RecordKind.heaviestWeight,
        value: 102.5,
        previous: 100,
        isBaseline: false,
      ),
    ]);
  });

  test('a tie earns nothing', () {
    final result = evaluate(bench, [
      makeSet(kg: 100, reps: 1),
    ], before: benchBests);
    expect(result.hits, isEmpty);
    expect(result.after.values, benchBests);
  });

  test('a difference below the tolerance is a tie', () {
    final result = evaluate(bench, [
      makeSet(kg: 100 + recordEpsilon / 2, reps: 1),
    ], before: benchBests);
    expect(result.hits, isEmpty);
  });

  test('a later, better set takes over the record of the session', () {
    final result = evaluate(bench, [
      makeSet(id: 'a', kg: 105, reps: 1),
      makeSet(id: 'b', kg: 110, reps: 1),
      makeSet(id: 'c', kg: 110, reps: 1),
    ], before: benchBests);
    final heaviest = result.hits.where(
      (h) => h.kind == RecordKind.heaviestWeight,
    );
    expect(heaviest.single.setId, 'b');
    expect(heaviest.single.previous, 100);
  });

  test('session records have no set and add up all sets', () {
    final result = evaluate(bench, [
      for (var i = 0; i < 4; i++) makeSet(kg: 80, reps: 5),
    ], before: benchBests);
    expect(result.hits, [
      const RecordHit(
        kind: RecordKind.bestSessionVolume,
        value: 1600,
        previous: 1500,
        isBaseline: false,
      ),
    ]);
  });

  test('unchecked sets never count', () {
    expect(
      evaluate(bench, [makeSet(kg: 200, reps: 5, done: false)]).hits,
      isEmpty,
    );
  });

  test('warm-ups count only when the setting is on', () {
    final sets = [makeSet(kg: 120, reps: 1, type: SetType.warmup)];
    expect(evaluate(bench, sets, before: benchBests).hits, isEmpty);
    expect(
      evaluate(bench, sets, before: benchBests, includeWarmups: true).hits,
      isNotEmpty,
    );
  });

  test('sets above 12 reps give no 1RM record', () {
    final hits = evaluate(bench, [makeSet(kg: 60, reps: 15)]).hits;
    expect(hit(hits, RecordKind.bestE1rm), isNull);
    expect(hit(hits, RecordKind.bestSetVolume)!.value, 900);
  });

  test('weighted bodyweight uses added weight, and full load for 1RM', () {
    final hits =
        evaluate(weightedPullUp, [
          makeSet(kg: 20, reps: 1),
        ], bodyWeight: 80).hits;
    expect(hit(hits, RecordKind.heaviestWeight)!.value, 20);
    expect(hit(hits, RecordKind.bestE1rm)!.value, 100);
  });

  test('an unknown body weight gives no load-based records', () {
    final sets = [makeSet(kg: 20, reps: 5)];
    final hits = evaluate(weightedPullUp, sets).hits;
    expect(hits.map((h) => h.kind), [RecordKind.heaviestWeight]);
    final custom = weightedPullUp.copyWith(usesBodyWeight: false);
    expect(
      evaluate(custom, sets).hits.map((h) => h.kind),
      custom.type.recordKinds,
    );
  });

  test('the first body weight sets a baseline, not a record', () {
    ExerciseSession session(int day, double? bodyWeight) => ExerciseSession(
      workoutId: 'w$day',
      title: 'Pull',
      startedAt: DateTime(2025, 5, day),
      bodyWeightKg: bodyWeight,
      sets: [makeSet(kg: 20, reps: 5)],
    );
    final records = replayRecords(weightedPullUp, [
      session(1, null),
      session(2, 80),
    ], includeWarmups: false);
    expect(records.where((r) => !r.isBaseline), isEmpty);
    expect(
      records.singleWhere((r) => r.kind == RecordKind.bestSetVolume).value,
      500,
    );
  });

  test('assisted exercises have rep records only', () {
    final hits =
        evaluate(assistedDip, [
          makeSet(kg: 20, reps: 8),
          makeSet(kg: 20, reps: 6),
        ], bodyWeight: 80).hits;
    expect(
      {for (final h in hits) h.kind: h.value},
      {RecordKind.mostReps: 8, RecordKind.mostSessionReps: 14},
    );
  });

  test('timed and distance types record their own fields', () {
    expect(
      {
        for (final h in evaluate(plank, [makeSet(seconds: 90)]).hits)
          h.kind: h.value,
      },
      {RecordKind.longestDuration: 90},
    );
    expect(
      {
        for (final h
            in evaluate(running, [makeSet(metres: 5000, seconds: 1500)]).hits)
          h.kind: h.value,
      },
      {RecordKind.longestDistance: 5000, RecordKind.longestDuration: 1500},
    );
    expect(
      {
        for (final h in evaluate(sledPush, [makeSet(kg: 90, metres: 20)]).hits)
          h.kind: h.value,
      },
      {RecordKind.heaviestWeight: 90, RecordKind.longestDistance: 20},
    );
  });

  test('a zero weight sets no baseline', () {
    final hits = evaluate(bench, [makeSet(kg: 0, reps: 10)]).hits;
    expect(hits, isEmpty);
  });

  group('replay', () {
    ExerciseSession session(String id, int day, double kg) => ExerciseSession(
      workoutId: id,
      title: id,
      startedAt: DateTime(2025, 1, day),
      sets: [makeSet(id: '${id}_s', kg: kg, reps: 1)],
    );
    Iterable<(String, double?, bool)> heaviest(
      List<ExerciseSession> sessions,
    ) => replayRecords(bench, sessions, includeWarmups: false)
        .where((r) => r.kind == RecordKind.heaviestWeight)
        .map((r) => (r.workoutId, r.previousValue, r.isBaseline));

    test('chains previous values from oldest to newest', () {
      expect(
        heaviest([
          session('a', 1, 100),
          session('b', 2, 105),
          session('c', 3, 104),
        ]),
        [('a', null, true), ('b', 100.0, false)],
      );
    });
    test('deleting a session promotes a later one', () {
      expect(heaviest([session('a', 1, 100), session('c', 3, 104)]), [
        ('a', null, true),
        ('c', 100.0, false),
      ]);
    });
    test('uses the session start as the record date', () {
      final records = replayRecords(bench, [
        session('a', 7, 100),
      ], includeWarmups: false);
      expect(records.first.achievedAt, DateTime(2025, 1, 7));
    });
    test('no history gives no records', () {
      expect(replayRecords(bench, const [], includeWarmups: false), isEmpty);
    });
  });
}
