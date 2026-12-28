import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';

import '../helpers/fixtures.dart';

void main() {
  final t0 = DateTime(2025, 6, 2, 18);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

  group('session clock', () {
    final running = SessionClock(runningSince: t0);
    test(
      'counts while running',
      () => expect(elapsedSeconds(running, at(90)), 90),
    );
    test('pause keeps the elapsed time and resume continues', () {
      final paused = pauseClock(running, at(60));
      expect(elapsedSeconds(paused, at(500)), 60);
      final resumed = resumeClock(paused, at(500));
      expect(elapsedSeconds(resumed, at(530)), 90);
    });
    test('pausing or resuming twice changes nothing', () {
      final paused = pauseClock(running, at(60));
      expect(pauseClock(paused, at(90)), paused);
      expect(resumeClock(running, at(90)), running);
    });
    test('editing keeps the running or paused state', () {
      expect(elapsedSeconds(setElapsed(running, 600, at(60)), at(70)), 610);
      final paused = pauseClock(running, at(60));
      expect(
        setElapsed(paused, 600, at(60)),
        const SessionClock(accumulatedS: 600),
      );
      expect(setElapsed(paused, -5, at(60)).accumulatedS, 0);
    });
    test('a clock that moves backwards adds no negative time', () {
      expect(elapsedSeconds(running, at(-30)), 0);
    });
  });

  group('placeholders', () {
    WorkoutSet set({
      double? kg,
      int? reps,
      SetType type = SetType.normal,
      SetTargets targets = const SetTargets(),
    }) =>
        makeSet(kg: kg, reps: reps, type: type, targets: targets, done: false);
    List<Placeholder> resolve(
      List<WorkoutSet> sets, [
      List<WorkoutSet> lastSession = const [],
    ]) => resolvePlaceholders(sets, [
      for (final i in Iterable<int>.generate(sets.length))
        matchPrevious(sets, i, lastSession)?.values,
    ], lastSession: lastSession);
    List<(double?, int?)> shown(
      List<WorkoutSet> sets, [
      List<WorkoutSet> lastSession = const [],
    ]) => [
      for (final p in resolve(sets, lastSession))
        (p.values.weightKg, p.values.reps),
    ];
    const plan = SetTargets(weightKg: 70, repsMin: 8, repsMax: 12);

    test('later sets take the values of the first set', () {
      expect(shown([set(kg: 80, reps: 8), set(), set()]).skip(1), [
        (80, 8),
        (80, 8),
      ]);
    });
    test('each field follows the nearest set that has it', () {
      expect(shown([set(kg: 80, reps: 8), set(kg: 85), set()]).last, (85, 8));
    });
    test('without history, entered values beat the target', () {
      final result = resolve([set(kg: 80), set(targets: plan)]);
      expect(result.last.values, const SetValues(weightKg: 80, reps: 8));
      expect(result.last.showsRepRange, isTrue);
    });
    test('a plan with steps holds until a set departs from it', () {
      SetTargets kg(double v) =>
          SetTargets(weightKg: v, repsMin: 5, repsMax: 5);
      List<(double?, int?)> after(double first) => shown([
        set(kg: first, reps: 5, targets: kg(100)),
        set(targets: kg(95)),
        set(targets: kg(90)),
        set(),
      ]);
      expect(after(100), [(100, 5), (95, 5), (90, 5), (100, 5)]);
      expect(after(105).skip(1), [(105, 5), (105, 5), (105, 5)]);
    });
    test('entered reps replace the range hint', () {
      final result = resolve([set(reps: 8), set(targets: plan)]);
      expect(result.last.values.reps, 8);
      expect(result.last.showsRepRange, isFalse);
    });
    test('with history, typed and checked values never flow', () {
      final last = [
        makeSet(kg: 60, reps: 8),
        makeSet(kg: 65, reps: 6),
        makeSet(kg: 70, reps: 4),
      ];
      final checked = makeSet(kg: 80, reps: 10);
      expect(shown([checked, set(kg: 90), set(), set()], last), [
        (60, 8),
        (65, 6),
        (70, 4),
        // Beyond the end: the last set of the last session.
        (70, 4),
      ]);
    });
    test('history beats the target, and its reps replace the range', () {
      final last = [makeSet(kg: 60, reps: 5)];
      final result = resolve([set(targets: plan), set(targets: plan)], last);
      expect(result.first.values, const SetValues(weightKg: 60, reps: 5));
      expect(result.first.showsRepRange, isFalse);
      // The second set has no match, so its own plan counts.
      expect(result.last.values, const SetValues(weightKg: 70, reps: 8));
      expect(result.last.showsRepRange, isTrue);
    });
    test('the target fills a field that history lacks', () {
      final result = resolve([set(targets: plan)], [makeSet(kg: 60)]);
      expect(result.single.values, const SetValues(weightKg: 60, reps: 8));
      expect(result.single.showsRepRange, isTrue);
    });
    test('each kind of set has its own history', () {
      final last = [makeSet(kg: 60, reps: 8), makeSet(kg: 65, reps: 6)];
      expect(
        shown([
          set(kg: 20, reps: 10, type: SetType.warmup),
          set(type: SetType.warmup),
          set(kg: 80, reps: 9),
          set(type: SetType.failure),
          set(type: SetType.drop),
        ], last),
        [
          (null, null),
          // No warm-up last time, so the first one flows on.
          (20, 10),
          (60, 8),
          // A failure set is a working set, and those have history.
          (65, 6),
          (80, 9),
        ],
      );
    });
    test('a set without any source repeats the hint above', () {
      expect(shown([set(targets: plan), set()]).last, (70, 8));
      expect(shown([set()]).last, (null, null));
    });
    test('warm-up and drop sets never feed a working set', () {
      expect(
        shown([
          set(kg: 40, reps: 10, type: SetType.warmup),
          set(type: SetType.warmup),
          set(),
          set(kg: 80, reps: 8),
          set(type: SetType.drop),
          set(kg: 50, reps: 12, type: SetType.drop),
          set(type: SetType.drop),
          set(type: SetType.failure),
        ]),
        [
          (null, null),
          (40, 10),
          (null, null),
          (null, null),
          (80, 8),
          (80, 8),
          (50, 12),
          (80, 8),
        ],
      );
    });
    test('a planned warm-up ramp survives the first check', () {
      expect(
        shown([
          set(kg: 40, reps: 10, type: SetType.warmup),
          set(type: SetType.warmup, targets: const SetTargets(weightKg: 60)),
        ]).last,
        (60, 10),
      );
    });
  });

  group('the next set', () {
    var minute = 0;
    WorkoutSet done([SetType type = SetType.normal]) => makeSet(
      type: type,
    ).copyWith(completedAt: () => DateTime(2025, 1, 1, 12, minute++));
    WorkoutSet open(String id, [SetType type = SetType.normal]) =>
        makeSet(id: id, type: type, done: false);
    String? next(List<WorkoutExercise> all) => nextOpenSet(all)?.set.id;

    test('is the first open set before any check', () {
      expect(
        next([
          makeItem(bench, []),
          makeItem(squat, [open('a')]),
        ]),
        'a',
      );
      expect(
        next([
          makeItem(bench, [done()]),
        ]),
        isNull,
      );
    });
    test('follows the last check, not the order of the cards', () {
      final first = makeItem(bench, [open('a')]);
      expect(
        next([
          first,
          makeItem(squat, [open('w'), done(), open('b')]),
        ]),
        'b',
      );
      expect(
        next([
          first,
          makeItem(squat, [done()]),
          makeItem(plank, [open('c')]),
        ]),
        'c',
      );
      expect(
        next([
          first,
          makeItem(squat, [done()]),
        ]),
        'a',
      );
    });
    test('leaves out warm-ups that were skipped', () {
      final card = makeItem(bench, [open('w', SetType.warmup), done()]);
      expect(next([card]), isNull);
      expect(
        next([
          card,
          makeItem(squat, [open('a')]),
        ]),
        'a',
      );
    });
    test('alternates in a superset, but keeps a drop set with its set', () {
      WorkoutExercise member(Exercise e, List<WorkoutSet> sets) =>
          makeItem(e, sets).copyWith(supersetGroup: () => 0);
      expect(
        next([
          member(bench, [done(), open('a')]),
          member(squat, [open('b')]),
        ]),
        'b',
      );
      expect(
        next([
          member(bench, [done(), open('d', SetType.drop)]),
          member(squat, [open('b')]),
        ]),
        'd',
      );
    });
    test('has the number that the logger shows', () {
      final sets = [
        open('w', SetType.warmup),
        open('a'),
        open('d', SetType.drop),
        open('b'),
      ];
      expect(
        [for (final s in sets) setPositionLabel(sets, s.id)],
        ['Warm-up 1 of 1', 'Set 1 of 2', 'Drop set', 'Set 2 of 2'],
      );
    });
  });

  group('firstInvalidField', () {
    const full = SetValues(
      weightKg: 10,
      reps: 5,
      durationS: 30,
      distanceM: 100,
    );
    test('accepts complete values for every type', () {
      for (final type in ExerciseType.values) {
        expect(firstInvalidField(type, full), isNull, reason: type.name);
      }
    });
    test('reports the first missing field for every type', () {
      for (final type in ExerciseType.values) {
        expect(
          firstInvalidField(type, const SetValues()),
          type.fields.first,
          reason: type.name,
        );
      }
    });
    test('zero weight is valid, zero reps, time, and distance are not', () {
      expect(
        firstInvalidField(
          ExerciseType.weightReps,
          const SetValues(weightKg: 0, reps: 5),
        ),
        isNull,
      );
      expect(
        firstInvalidField(
          ExerciseType.weightReps,
          const SetValues(weightKg: 10, reps: 0),
        ),
        SetField.reps,
      );
      expect(
        firstInvalidField(ExerciseType.duration, const SetValues(durationS: 0)),
        SetField.duration,
      );
      expect(
        firstInvalidField(
          ExerciseType.distanceDuration,
          const SetValues(distanceM: 0, durationS: 5),
        ),
        SetField.distance,
      );
    });
  });

  group('matchPrevious', () {
    final previous = [
      makeSet(id: 'pw', type: SetType.warmup),
      makeSet(id: 'p1'),
      makeSet(id: 'p2'),
    ];
    test('matches by rank within the same type', () {
      final current = [
        makeSet(),
        makeSet(type: SetType.warmup),
        makeSet(),
        makeSet(),
      ];
      expect(matchPrevious(current, 0, previous)!.id, 'p1');
      expect(matchPrevious(current, 1, previous)!.id, 'pw');
      expect(matchPrevious(current, 2, previous)!.id, 'p2');
      expect(matchPrevious(current, 3, previous), isNull);
    });
    test('finds nothing for a new type', () {
      expect(matchPrevious([makeSet(type: SetType.drop)], 0, previous), isNull);
    });
  });

  group('shouldStartRest', () {
    bool rest(List<WorkoutExercise> all, String exercise, String set) =>
        shouldStartRest(all: all, exerciseId: exercise, setId: set);

    test('starts after a normal set, also after the last one', () {
      final all = [
        makeItem(bench, [makeSet(id: 'a1'), makeSet(id: 'a2')], id: 'A'),
      ];
      expect(rest(all, 'A', 'a1'), isTrue);
      expect(rest(all, 'A', 'a2'), isTrue);
    });
    test('does not start before an open drop set', () {
      final all = [
        makeItem(bench, [
          makeSet(id: 'a1'),
          makeSet(id: 'a2', type: SetType.drop, done: false),
        ], id: 'A'),
      ];
      expect(rest(all, 'A', 'a1'), isFalse);
      expect(rest(all, 'A', 'a2'), isTrue);
    });

    List<WorkoutExercise> superset({required bool b1Done}) => [
      makeItem(
        bench,
        [
          makeSet(id: 'aw', type: SetType.warmup),
          makeSet(id: 'a1'),
          makeSet(id: 'a2', done: false),
        ],
        id: 'A',
        superset: 1,
      ),
      makeItem(squat, [makeSet(id: 'x', done: false)], id: 'X'),
      makeItem(pullUp, [makeSet(id: 'b1', done: b1Done)], id: 'B', superset: 1),
    ];
    test('waits for the last exercise of a superset round', () {
      expect(rest(superset(b1Done: false), 'A', 'a1'), isFalse);
      expect(rest(superset(b1Done: true), 'A', 'a1'), isTrue);
      expect(rest(superset(b1Done: false), 'B', 'b1'), isTrue);
    });
    test('starts when the partner has no set in this round', () {
      expect(rest(superset(b1Done: true), 'A', 'a2'), isTrue);
    });
    test('warm-ups do not shift the rounds', () {
      expect(rest(superset(b1Done: false), 'A', 'aw'), isTrue);
    });
    test('unknown IDs never start a rest', () {
      expect(rest(superset(b1Done: true), 'nope', 'a1'), isFalse);
      expect(rest(superset(b1Done: true), 'A', 'nope'), isFalse);
    });
  });

  group('supersets', () {
    WorkoutExercise item(String id, int? group, {bool open = true}) =>
        makeItem(bench, [makeSet(done: !open)], id: id, superset: group);

    test('next exercise wraps around the group', () {
      final all = [item('A', 1), item('X', null), item('B', 1), item('C', 1)];
      expect(nextSupersetExercise(all, 'A'), 'B');
      expect(nextSupersetExercise(all, 'C'), 'A');
      expect(nextSupersetExercise(all, 'X'), isNull);
    });
    test('next exercise skips finished members', () {
      final all = [item('A', 1), item('B', 1, open: false), item('C', 1)];
      expect(nextSupersetExercise(all, 'A'), 'C');
      expect(
        nextSupersetExercise([item('A', 1), item('B', 1, open: false)], 'A'),
        isNull,
      );
    });
    test('normalise dissolves groups of one only', () {
      final all = normaliseSupersets([
        item('A', 1),
        item('B', 2),
        item('C', 2),
      ]);
      expect(all.map((e) => e.supersetGroup), [null, 2, 2]);
    });
  });

  test('rest falls back from workout to exercise to settings', () {
    expect(resolveRest(workoutExercise: 60, exercise: 120, fallback: 90), 60);
    expect(resolveRest(exercise: 120, fallback: 90), 120);
    expect(resolveRest(fallback: 90), 90);
    expect(resolveRest(workoutExercise: 0, exercise: 120, fallback: 90), 0);
  });

  group('hasStructuralChange', () {
    final routine = makeRoutine({bench: 2, squat: 1});
    WorkoutDetail workout({
      List<Exercise> order = const [bench, squat],
      int benchSets = 2,
      SetType type = SetType.normal,
      int? group,
    }) => makeWorkout([
      for (final e in order)
        makeItem(e, [
          for (var i = 0; i < (e == bench ? benchSets : 1); i++)
            makeSet(kg: 50, reps: 3, type: type),
        ], superset: group),
    ]);

    test('different values alone are no change', () {
      expect(hasStructuralChange(routine, workout()), isFalse);
    });
    test('detects set count, set type, order, and removal', () {
      expect(hasStructuralChange(routine, workout(benchSets: 3)), isTrue);
      expect(hasStructuralChange(routine, workout(type: SetType.drop)), isTrue);
      expect(
        hasStructuralChange(routine, workout(order: [squat, bench])),
        isTrue,
      );
      expect(hasStructuralChange(routine, workout(order: [bench])), isTrue);
    });
    test('detects a new superset but ignores group numbers', () {
      expect(hasStructuralChange(routine, workout(group: 3)), isTrue);
      final grouped = routine.copyWith(
        exercises: [
          for (final e in routine.exercises) e.copyWith(supersetGroup: () => 1),
        ],
      );
      expect(hasStructuralChange(grouped, workout(group: 3)), isFalse);
    });
  });

  test('default titles', () {
    String title(int hour) => defaultTitle(DateTime(2025, 6, 2, hour));
    expect(title(5), 'Morning workout');
    expect(title(12), 'Afternoon workout');
    expect(title(17), 'Evening workout');
    expect(title(22), 'Night workout');
    expect(title(4), 'Night workout');
    expect(defaultTitle(t0, routineName: 'Push day'), 'Push day');
    expect(defaultTitle(t0, routineName: '  '), 'Evening workout');
  });
}
