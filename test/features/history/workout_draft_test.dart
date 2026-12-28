import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/history/application/workout_draft.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

void main() {
  final now = fixtureNow;

  WorkoutDraft draftOf(List<WorkoutExercise> items) =>
      WorkoutDraft(makeWorkout(items, startedAt: DateTime(2025, 6, 1, 9)));

  WorkoutDraft benchDraft() => draftOf([
    makeItem(bench, [makeSet(id: 's1', kg: 60, reps: 5)], id: 'e1'),
  ]);

  test('is dirty only while it differs from the original', () {
    final draft = benchDraft();
    expect(draft.isDirty, isFalse);
    draft.setValue('s1', SetField.reps, 6);
    expect(draft.isDirty, isTrue);
    draft.setValue('s1', SetField.reps, 5);
    expect(draft.isDirty, isFalse);
    draft.setNotes('');
    expect(draft.isDirty, isFalse);
  });

  test('typing notifies once, not on every keystroke', () {
    final draft = benchDraft();
    var calls = 0;
    draft.addListener(() => calls++);
    draft.setValue('s1', SetField.weight, 6);
    draft.setValue('s1', SetField.weight, 62);
    draft.setValue('s1', SetField.weight, 62.5);
    expect(calls, 1);
  });

  test('a new set repeats the last one and counts as completed', () {
    final draft = benchDraft()..addSet('e1');
    final sets = draft.exercises.single.sets;
    expect(sets.last.values, sets.first.values);
    expect(sets.last.isCompleted, isTrue);
    expect(sets.last.id, isNot(sets.first.id));
  });

  test('undo puts a removed set back in its place', () {
    final draft = draftOf([
      makeItem(bench, [
        makeSet(id: 'a', kg: 1, reps: 1),
        makeSet(id: 'b', kg: 2, reps: 1),
        makeSet(id: 'c', kg: 3, reps: 1),
      ], id: 'e1'),
    ]);
    final undo = draft.removeSet('b');
    expect(draft.exercises.single.sets.map((s) => s.id), ['a', 'c']);
    undo();
    undo();
    expect(draft.exercises.single.sets.map((s) => s.id), ['a', 'b', 'c']);
    expect(draft.isDirty, isFalse);
  });

  test('replacing with another type clears the values', () {
    final draft = benchDraft()..replaceExercise('e1', squat);
    expect(draft.exercises.single.sets.single.values.weightKg, 60);
    draft.replaceExercise('e1', plank);
    expect(draft.exercises.single.sets.single.values.isEmpty, isTrue);
  });

  test('cleared sets get new IDs, so the inputs drop their text', () {
    final draft = benchDraft()..replaceExercise('e1', squat);
    expect(draft.exercises.single.sets.single.id, 's1');
    draft.setValue('s1', SetField.reps, 0);
    draft.validate(now: now);
    draft.replaceExercise('e1', plank);
    expect(draft.exercises.single.sets.single.id, isNot('s1'));
    // The marked set is gone.
    expect(draft.problem, isNull);
  });

  test('undo after a replacement does not bring back old values', () {
    final draft = benchDraft()..addSet('e1');
    final undo = draft.removeSet('s1');
    draft.replaceExercise('e1', plank);
    undo();
    final sets = draft.exercises.single.sets;
    expect(sets, hasLength(2));
    expect(sets.first.values.isEmpty, isTrue);
  });

  test('supersets join, grow, and dissolve', () {
    final draft = draftOf([
      for (final id in ['a', 'b', 'c'])
        makeItem(bench, [makeSet(kg: 1, reps: 1)], id: id),
    ]);
    List<int?> groups() => [for (final e in draft.exercises) e.supersetGroup];
    draft.joinPrevious('a');
    expect(groups(), [null, null, null]);
    draft.joinPrevious('b');
    expect(groups()[0], isNotNull);
    expect(groups(), [groups()[0], groups()[0], null]);
    draft.joinPrevious('c');
    expect(groups().toSet(), hasLength(1));
    draft.removeExercise('c');
    draft.leaveSuperset('a');
    expect(groups(), [null, null]);
  });

  group('validate', () {
    test('finds the first missing or zero value', () {
      final draft = benchDraft();
      expect(draft.validate(now: now), isNull);
      draft.setValue('s1', SetField.reps, 0);
      expect(draft.validate(now: now), (
        error: DraftError.invalidSet,
        setId: 's1',
        field: SetField.reps,
      ));
      draft.setValue('s1', SetField.reps, 3);
      expect(draft.problem, isNull);
      draft.addExercises([plank]);
      expect(draft.validate(now: now)?.field, SetField.duration);
    });

    test('rejects a future start and a workout without sets', () {
      final draft = benchDraft()..setStart(now.add(const Duration(minutes: 1)));
      expect(draft.validate(now: now)?.error, DraftError.startInFuture);
      draft
        ..setStart(now)
        ..removeSet('s1');
      expect(draft.validate(now: now)?.error, DraftError.noSets);
    });
  });

  test('a saved draft updates totals, records, day, and set times', () async {
    final env = await createEnv();
    await env.logWorkout([
      makeItem(bench, [makeSet(kg: 100, reps: 5)]),
    ], startedAt: DateTime(2025, 5, 1, 9));
    final id = await env.logWorkout([
      makeItem(bench, [
        makeSet(
          id: 'top',
          kg: 90,
          reps: 5,
        ).copyWith(completedAt: () => DateTime(2025, 5, 8, 9, 10)),
      ]),
      makeItem(plank, [makeSet(id: 'plank', seconds: 30)]),
    ], startedAt: DateTime(2025, 5, 8, 9));
    final before = (await env.workouts.getDetail(id))!;
    expect(before.workout.recordCount, 0);

    final draft =
        WorkoutDraft(before)
          ..setTitle('  ')
          ..setStart(DateTime(2025, 5, 9, 9))
          ..setValue('top', SetField.weight, 120)
          ..removeSet('plank');
    expect(draft.validate(now: now), isNull);
    await env.workouts.saveEdited(draft.toDetail());

    final after = (await env.workouts.getDetail(id))!;
    expect(after.workout.title, before.workout.title);
    expect(after.workout.day, epochDayOf(DateTime(2025, 5, 9)));
    expect(after.workout.totals.workingVolumeKg, 600);
    expect(after.workout.recordCount, 4);
    expect(after.exercises, hasLength(1));
    expect(
      after.exercises.single.sets.single.completedAt,
      DateTime(2025, 5, 9, 9, 10),
    );
  });
}
