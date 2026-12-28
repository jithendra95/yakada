import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/live_events.dart';
import 'package:yakada/features/live/application/live_workout_controller.dart';
import 'package:yakada/features/live/application/stopwatch_controller.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';
import 'live_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEnv env;

  Future<void> init({AppSettings settings = const AppSettings()}) async {
    env = await createLiveEnv(settings: settings);
    addTearDown(env.dispose);
  }

  group('persistence', () {
    test('coalesces keystrokes into one write', () async {
      await init();
      await env.openWith([bench]);
      final id = env.setId(0);
      env.spy.setWrites = 0;
      for (final kg in [1.0, 10.0, 100.0]) {
        env.type(id, kg: kg);
      }
      env.type(id, reps: 5);
      await env.settle();
      expect(env.spy.setWrites, 0);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await env.settle();
      expect(env.spy.setWrites, 1);
      final stored = await env.storedSet(id);
      expect(stored.values, const SetValues(weightKg: 100, reps: 5));
    });

    test('flushes when the app leaves the foreground', () async {
      await init();
      await env.openWith([bench]);
      env.type(env.setId(0), kg: 60);
      env.lifecycle.set(AppLifecycleState.inactive);
      await env.settle();
      expect((await env.storedSet(env.setId(0))).values.weightKg, 60);
    });

    test('a relaunch restores values and the rest timer', () async {
      await init();
      await env.openWith([bench]);
      final id = env.setId(0);
      env.type(id, kg: 60, reps: 8);
      env.live.toggleComplete(id);
      await env.live.flush();
      await env.settle();
      final endsAt = env.restState!.endsAt;

      final relaunched = await TestEnv.create(database: env.db);
      addTearDown(relaunched.container.dispose);
      relaunched.advance(const Duration(seconds: 30));
      final live = await relaunched.open();
      expect(live!.sets[id]!.isCompleted, isTrue);
      expect(live.sets[id]!.values, const SetValues(weightKg: 60, reps: 8));
      expect(relaunched.restState!.endsAt, endsAt);
    });

    test('retries once, then reports the error and keeps the change', () async {
      await init();
      await env.openWith([bench]);
      final id = env.setId(0);
      env.spy.failures = 1;
      env.type(id, kg: 50);
      expect(await env.live.flush(), isTrue);
      expect(env.container.read(liveSaveFailedProvider), isFalse);

      env.spy.failures = 2;
      env.type(id, kg: 55);
      expect(await env.live.flush(), isFalse);
      expect(env.container.read(liveSaveFailedProvider), isTrue);

      expect(await env.live.flush(), isTrue);
      expect(env.container.read(liveSaveFailedProvider), isFalse);
      expect((await env.storedSet(id)).values.weightKg, 55);
    });

    test('drops pending writes when another workout becomes active', () async {
      await init();
      await env.openWith([bench]);
      final oldSet = env.setId(0);
      final oldExercise = env.state.exerciseOrder.single;
      env.type(oldSet, kg: 80);
      env.spy.writtenSets.clear();

      await env.active.discard();
      final next = await env.active.startEmpty();
      // This write is queued before the controller learns about the change.
      env.live.setNote(oldExercise, 'Too late');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await env.settle();

      expect(env.spy.writtenSets, isEmpty);
      expect(env.state.workout.id, next);
      expect(env.state.exerciseOrder, isEmpty);
      expect((await env.active.load())!.exercises, isEmpty);
      expect(env.container.read(liveSaveFailedProvider), isFalse);
    });
  });

  group('checking sets', () {
    test('accepts placeholders: input, then previous, then target', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 80, reps: 6)]),
      ]);
      await env.routines.save(makeRoutine({bench: 1}));
      await env.active.startFromRoutine('r1');
      await env.open();
      final id = env.setId(0);
      expect(
        env.state.placeholderOf(id).values,
        const SetValues(weightKg: 80, reps: 6),
      );
      expect(env.state.placeholderOf(id).showsRepRange, isFalse);
      env.type(id, reps: 10);
      expect(env.live.toggleComplete(id).status, ToggleStatus.completed);
      expect(
        env.state.sets[id]!.values,
        const SetValues(weightKg: 80, reps: 10),
      );
    });

    test('an exercise that occurs twice continues its previous sets', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5), makeSet(kg: 95, reps: 5)]),
        makeItem(squat, [makeSet(kg: 140, reps: 5)]),
        makeItem(bench, [makeSet(kg: 60, reps: 12)]),
      ]);
      final live = await env.openWith([bench, squat, bench]);
      env.live.addSet(live.exerciseOrder.first);
      expect(env.state.previousOf(env.setId(0))!.weightKg, 100);
      expect(env.state.previousOf(env.setId(0, 1))!.weightKg, 95);
      expect(env.state.previousOf(env.setId(1))!.weightKg, 140);
      expect(env.state.previousOf(env.setId(2))!.weightKg, 60);
    });

    test('with history, no set takes a value of today', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5), makeSet(kg: 95, reps: 6)]),
      ]);
      await env.routines.save(makeRoutine({bench: 2}));
      await env.active.startFromRoutine('r1');
      await env.open();
      final card = env.state.exerciseOrder.single;
      env.type(env.setId(0), kg: 120, reps: 3);
      env.live.toggleComplete(env.setId(0));
      final added = env.live.addSet(card)!;
      for (final id in [env.setId(0, 1), added]) {
        expect(
          env.state.placeholderOf(id).values,
          const SetValues(weightKg: 95, reps: 6),
        );
        expect(env.state.placeholderOf(id).showsRepRange, isFalse);
      }
    });

    test('a second card past the history shows its last set', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5)]),
      ]);
      await env.openWith([bench, bench]);
      env.live.addSet(env.state.exerciseOrder.last);
      env.type(env.setId(1), kg: 50, reps: 20);
      expect(env.state.previousOf(env.setId(1)), isNull);
      expect(
        env.state.placeholderOf(env.setId(1, 1)).values,
        const SetValues(weightKg: 100, reps: 5),
      );
    });

    test('calculated warm-ups win over older warm-ups', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [
          makeSet(kg: 20, reps: 10, type: SetType.warmup),
          makeSet(kg: 100, reps: 5),
        ]),
      ]);
      final live = await env.openWith([bench]);
      const step = SetValues(weightKg: 40, reps: 5);
      env.live.insertWarmups(live.exerciseOrder.single, const [step]);
      expect(env.state.effectiveValues(env.setId(0)), step);
    });

    test('a new previous-values mode leaves no stale values', () async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5)]),
      ]);
      await env.routines.save(makeRoutine({bench: 1, squat: 1}));
      await env.active.startFromRoutine('r1');
      await env.open();
      expect(env.state.placeholderOf(env.setId(0)).values.weightKg, 100);
      env.live.removeExercise(env.state.exerciseOrder.first);
      await env.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(previousMode: PreviousMode.sameRoutine));
      await env.settle();
      await env.live.addExercises([bench.id]);
      final id = env.setId(1);
      expect(env.state.previousOf(id), isNull);
      expect(env.state.placeholderOf(id).values.isEmpty, isTrue);
    });

    test('missing and zero values block completion', () async {
      await init();
      await env.openWith([bench, plank]);
      final id = env.setId(0);
      expect(env.live.toggleComplete(id).invalidField, SetField.weight);
      env.type(id, kg: 0, reps: 0);
      expect(env.live.toggleComplete(id).invalidField, SetField.reps);
      expect(
        env.live.toggleComplete(env.setId(1)).invalidField,
        SetField.duration,
      );
      expect(env.state.completedSets, 0);
      expect(env.restState, isNull);
    });

    test('an edit that empties a checked set reopens it', () async {
      await init();
      await env.openWith([bench]);
      final id = env.setId(0);
      env.type(id, kg: 60, reps: 5);
      env.live.toggleComplete(id);
      env.live.setValue(id, SetField.reps, null);
      expect(env.state.sets[id]!.isCompleted, isTrue);
      expect(env.live.reopenInvalid(), 1);
      expect(env.state.sets[id]!.isCompleted, isFalse);
      expect(env.restState, isNull);
    });

    test('a new set copies the set above as placeholders', () async {
      await init();
      await env.openWith([bench]);
      env.type(env.setId(0), kg: 72.5, reps: 6);
      final added = env.live.addSet(env.state.exerciseOrder.first)!;
      expect(env.state.sets[added]!.values.isEmpty, isTrue);
      expect(
        env.state.placeholderOf(added).values,
        const SetValues(weightKg: 72.5, reps: 6),
      );
    });

    test('open sets follow the first set until they are typed', () async {
      await init();
      final live = await env.openWith([bench]);
      final card = live.exerciseOrder.first;
      env.live
        ..addSet(card)
        ..addSet(card);
      final [a, b, c] = env.state.exercises[card]!.setIds;
      SetValues shown(String id) => env.state.placeholderOf(id).values;
      env.type(a, kg: 80, reps: 8);
      expect(shown(c), const SetValues(weightKg: 80, reps: 8));
      env.type(b, kg: 85);
      expect(shown(c), const SetValues(weightKg: 85, reps: 8));
      env.type(a, kg: 90);
      expect(env.state.sets[b]!.values.weightKg, 85);
      env.live.setValue(a, SetField.reps, null);
      expect(shown(c).reps, isNull);

      env.type(a, reps: 8);
      expect(env.live.toggleComplete(b).status, ToggleStatus.completed);
      expect(env.state.sets[b]!.values, const SetValues(weightKg: 85, reps: 8));
      // Nobody checked the last set, so storage holds no value for it.
      await env.live.flush();
      expect((await env.storedSet(c)).values.isEmpty, isTrue);
    });

    test('undo restores a deleted set at its position', () async {
      await init();
      final live = await env.openWith([bench]);
      final e = live.exerciseOrder.first;
      env.live
        ..addSet(e)
        ..addSet(e);
      final ids = env.state.exercises[e]!.setIds;
      env.type(ids[1], kg: 42);
      final removed = env.live.removeSet(ids[1])!;
      await env.live.flush();
      expect((await env.active.load())!.exercises.single.sets, hasLength(2));
      env.live.undoRemoveSet(removed);
      await env.live.flush();
      final stored = (await env.active.load())!.exercises.single.sets;
      expect(stored.map((s) => s.id), ids);
      expect(stored[1].values.weightKg, 42);
    });

    test('the stopwatch writes the time and stops on check', () async {
      await init();
      await env.openWith([plank]);
      final id = env.setId(0);
      env.live.startStopwatch(id);
      env.advance(const Duration(seconds: 45));
      expect(env.live.toggleComplete(id).status, ToggleStatus.completed);
      expect(env.state.sets[id]!.values.durationS, 45);
      expect(env.container.read(stopwatchProvider), isNull);
    });

    test('a unit switch keeps stored values and placeholders', () async {
      await init();
      await env.openWith([bench]);
      final id = env.setId(0);
      env.type(id, kg: 61.2, reps: 5);
      await env.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(weightUnit: WeightUnit.lb));
      env.live.toggleComplete(id);
      await env.live.flush();
      expect((await env.storedSet(id)).values.weightKg, 61.2);
    });
  });

  group('records', () {
    Future<void> withHistory() async {
      await init();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5)]),
      ]);
      await env.openWith([bench]);
    }

    test('a first performance is a silent baseline', () async {
      await init();
      await env.openWith([bench]);
      env.type(env.setId(0), kg: 100, reps: 5);
      expect(env.live.toggleComplete(env.setId(0)).records, isEmpty);
      expect(env.state.medals, isEmpty);
    });

    test('medals follow checks, edits, and unchecks', () async {
      await withHistory();
      final id = env.setId(0);
      env.type(id, kg: 105, reps: 5);
      final kinds = env.live.toggleComplete(id).records.map((r) => r.kind);
      expect(kinds, contains(RecordKind.heaviestWeight));
      expect(env.state.medals[id], contains(RecordKind.heaviestWeight));

      env.type(id, kg: 100);
      expect(env.state.medals, isEmpty);
      env.type(id, kg: 110);
      expect(env.state.medals[id], contains(RecordKind.heaviestWeight));
      env.live.toggleComplete(id);
      expect(env.state.medals, isEmpty);
    });

    test('a session record is announced once', () async {
      await withHistory();
      final e = env.state.exerciseOrder.first;
      env.type(env.setId(0), kg: 90, reps: 6);
      final first = env.live.toggleComplete(env.setId(0));
      expect(
        first.records.map((r) => r.kind),
        contains(RecordKind.bestSessionVolume),
      );
      final second = env.live.toggleComplete(env.live.addSet(e)!);
      expect(second.status, ToggleStatus.completed);
      expect(second.records, isEmpty);
    });
  });

  group('exercises', () {
    test('replacing with another type clears values and keeps sets', () async {
      await init();
      final live = await env.openWith([bench]);
      final e = live.exerciseOrder.first;
      env.type(env.setId(0), kg: 60, reps: 5);
      env.live.addSet(e);
      env.live.toggleComplete(env.setId(0));
      await env.live.replaceExercise(e, squat.id);
      expect(env.state.sets[env.setId(0)]!.values.weightKg, 60);

      await env.live.replaceExercise(e, plank.id);
      await env.live.flush();
      expect(env.restState, isNull);
      final stored = (await env.active.load())!.exercises.single;
      expect(stored.exercise.id, plank.id);
      expect(stored.sets, hasLength(2));
      expect(
        stored.sets.every((s) => s.values.isEmpty && !s.isCompleted),
        isTrue,
      );
    });

    test('a replacement with history drops the old plan', () async {
      await init();
      await env.logWorkout([
        makeItem(squat, [makeSet(kg: 140, reps: 5)]),
      ]);
      await env.routines.save(makeRoutine({bench: 2}));
      await env.active.startFromRoutine('r1');
      await env.open();
      await env.live.replaceExercise(env.state.exerciseOrder.single, squat.id);
      for (final i in [0, 1]) {
        expect(
          env.state.placeholderOf(env.setId(0, i)).values,
          const SetValues(weightKg: 140, reps: 5),
        );
      }
    });

    test('supersets merge, and a group of one dissolves', () async {
      await init();
      final order = (await env.openWith([bench, squat, plank])).exerciseOrder;
      env.live
        ..groupSuperset(order[0], order[1])
        ..groupSuperset(order[2], order[0]);
      expect(
        env.state.exercises.values.map((e) => e.supersetGroup).toSet(),
        hasLength(1),
      );
      expect(env.state.supersetLabel(order[0]), 'A');
      env.live
        ..removeExercise(order[2])
        ..leaveSuperset(order[1]);
      await env.live.flush();
      final stored = (await env.active.load())!.exercises;
      expect(stored.map((e) => e.supersetGroup), [null, null]);
    });

    test('reorder saves positions', () async {
      await init();
      final order = (await env.openWith([bench, squat, plank])).exerciseOrder;
      env.live.reorder([order[2], order[0], order[1]]);
      await env.live.flush();
      expect((await env.active.load())!.exercises.map((e) => e.exercise.id), [
        plank.id,
        bench.id,
        squat.id,
      ]);
    });

    test('warm-ups go above the first normal set', () async {
      await init();
      final live = await env.openWith([bench]);
      final normal = env.setId(0);
      env.live.insertWarmups(live.exerciseOrder.first, const [
        SetValues(weightKg: 40, reps: 5),
        SetValues(weightKg: 60, reps: 3),
      ]);
      final sets = env.state.setsOf(live.exerciseOrder.first);
      expect(sets.map((s) => s.type), [
        SetType.warmup,
        SetType.warmup,
        SetType.normal,
      ]);
      expect(sets.last.id, normal);
      expect(env.state.viewOf(normal)!.number, 1);
      expect(env.live.toggleComplete(sets.first.id).status.name, 'completed');
      expect(env.state.totals.warmupSets, 1);
    });

    test('a pinned note reaches the library and the card', () async {
      await init();
      final id = (await env.openWith([bench])).exerciseOrder.first;
      await env.live.setPinnedNote(id, ' Elbows in ');
      expect(env.state.exercises[id]!.exercise.pinnedNote, 'Elbows in');
      expect((await env.exercises.getById(bench.id))!.pinnedNote, 'Elbows in');
    });
  });

  group('rest time', () {
    Future<int?> stored() async =>
        (await env.exercises.getById(bench.id))!.restSeconds;

    test('a routine rest changes here only', () async {
      await init();
      final routine = makeRoutine({bench: 1});
      await env.routines.save(
        routine.copyWith(
          exercises: [
            routine.exercises.single.copyWith(restSeconds: () => 180),
          ],
        ),
      );
      await env.active.startFromRoutine('r1');
      final id = (await env.open())!.exerciseOrder.single;
      await env.live.setRest(id, 60);
      expect(env.state.exercises[id]!.restSeconds, 60);
      expect(await stored(), isNull);
    });

    test('without a routine rest, each change moves the default', () async {
      await init();
      final id = (await env.openWith([bench])).exerciseOrder.single;
      // The second change comes before the library stream reports the first.
      final first = env.live.setRest(id, 120);
      await env.live.setRest(id, 150);
      await first;
      expect(await stored(), 150);
    });
  });

  group('session', () {
    test('pause and a new start survive a reload', () async {
      await init();
      await env.openWith([bench]);
      env.advance(const Duration(minutes: 10));
      env.live.pause();
      env.live.setStart(env.now.add(const Duration(days: 1)));
      env.advance(const Duration(minutes: 5));
      await env.live.flush();
      final stored = (await env.active.load())!.workout;
      expect(elapsedSeconds(stored.clock, env.now), 600);
      expect(
        stored.startedAt.isAfter(env.now),
        isFalse,
        reason: 'A start in the future becomes the current time.',
      );
    });

    test('finishing without a completed set fails and keeps it', () async {
      await init();
      await env.openWith([bench]);
      await expectLater(
        env.live.finish(
          FinishInput(title: 'T', startedAt: env.now, durationS: 1),
        ),
        throwsStateError,
      );
      expect(await env.active.load(), isNotNull);
      env.type(env.setId(0), kg: 33);
      await env.live.flush();
      expect((await env.storedSet(env.setId(0))).values.weightKg, 33);
    });

    test('finish saves, updates the routine, and clears the timer', () async {
      await init();
      await env.routines.save(makeRoutine({bench: 1}));
      await env.active.startFromRoutine('r1');
      await env.open();
      expect(await env.live.routineChanged(), isFalse);
      await env.live.addExercises([pushUp.id]);
      expect(await env.live.routineChanged(), isTrue);
      env.type(env.setId(0), kg: 60);
      env.type(env.setId(1), reps: 20);
      env.live
        ..toggleComplete(env.setId(0))
        ..toggleComplete(env.setId(1));
      await env.settle();
      expect(env.notifications.pending, isNotNull);

      final result = await env.live.finish(
        FinishInput(title: 'Push', startedAt: env.now, durationS: 600),
        updateRoutine: true,
      );
      await env.settle();
      expect(result.routineUpdated, isTrue);
      expect(env.notifications.pending, isNull);
      expect(env.container.read(liveWorkoutProvider).value, isNull);
      expect((await env.routines.getDetail('r1'))!.exercises, hasLength(2));
      final saved = await env.workouts.getDetail(result.workoutId);
      expect(saved!.workout.totals.workingSets, 2);
    });
  });
}
