import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/routines/application/routine_draft.dart';
import 'package:yakada/features/routines/application/routine_estimate.dart';
import 'package:yakada/features/routines/application/routine_order.dart';
import 'package:yakada/features/routines/application/routine_text.dart';
import 'package:yakada/shared/format/formatters.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

class _BrokenRepository extends Fake implements ActiveWorkoutRepository {
  @override
  Future<Map<String, List<WorkoutSet>>> previousSets(
    List<String> exerciseIds, {
    String? routineId,
  }) async => throw StateError('Disk error');
}

void main() {
  group('RoutineDraft', () {
    late RoutineDraft draft;
    setUp(
      () => draft = RoutineDraft(makeRoutine({bench: 2, squat: 2, plank: 1})),
    );
    RoutineExercise at(int i) => draft.exercises[i];

    test('typing marks the draft dirty without a rebuild', () {
      var rebuilds = 0;
      draft.addListener(() => rebuilds++);
      final set = at(0).sets.last;
      draft.setValue(at(0).id, set.id, SetField.weight, 60);
      expect(draft.isDirty.value, isTrue);
      expect(rebuilds, 0);
      draft.setValue(at(0).id, set.id, SetField.weight, null);
      expect(draft.isDirty.value, isFalse);
    });

    test('white space alone is no change', () {
      draft.setName('Push day  ');
      draft.setNotes('  ');
      expect(draft.isDirty.value, isFalse);
      expect(draft.result.routine.notes, isNull);
    });

    test('orders swapped bounds and completes a single bound', () {
      final [a, b] = at(0).sets;
      draft.setRepBound(at(0).id, b.id, null, max: true);
      draft.setRepBound(at(0).id, b.id, 9, max: false);
      draft.setRepBound(at(0).id, a.id, 15, max: false);
      final [ra, rb] = draft.result.exercises.first.sets;
      expect((ra.targets.repsMin, ra.targets.repsMax), (12, 15));
      expect((rb.targets.repsMin, rb.targets.repsMax), (9, 9));
    });

    test('turning the range off keeps the lower bound', () {
      final id = at(0).id;
      expect(draft.usesRepRange(id), isTrue);
      draft.setRepRange(id, false);
      expect(at(0).sets.first.targets.repsMax, 8);
      draft.setRepRange(id, true);
      expect(at(0).sets.first.targets.repsMin, 8);
      expect(at(0).sets.first.targets.repsMax, isNull);
    });

    test('a new set copies targets, but a warm-up is not repeated', () {
      final id = at(0).id;
      final [first, last] = at(0).sets;
      draft.setValue(id, last.id, SetField.weight, 40);
      draft.setType(id, last.id, SetType.warmup);
      draft.setValue(id, first.id, SetField.weight, 80);
      draft.addSet(id);
      expect(at(0).sets.last.type, SetType.normal);
      expect(at(0).sets.map((s) => s.targets.weightKg), [80, 40, 80]);
      expect(at(0).sets.map((s) => s.id).toSet(), hasLength(3));
    });

    test('later sets follow a value until they get their own', () {
      final id = at(0).id;
      draft
        ..addSet(id)
        ..addSet(id);
      final [a, b, c, d] = [for (final s in at(0).sets) s.id];
      void weigh(String set, double? kg) =>
          draft.setValue(id, set, SetField.weight, kg);
      List<double?> weights() => [
        for (final s in at(0).sets) s.targets.weightKg,
      ];
      draft.setType(id, d, SetType.warmup);
      var rebuilds = 0;
      draft.addListener(() => rebuilds++);
      weigh(a, 60);
      expect(weights(), [60, 60, 60, null]);
      expect(rebuilds, 1);
      weigh(c, 10);
      // Typing 100 passes 10, which must not capture the last set.
      for (final kg in [1.0, 10.0, 100.0]) {
        weigh(a, kg);
      }
      expect(weights(), [100, 100, 10, null]);
      weigh(b, 90);
      weigh(a, null);
      expect(weights(), [null, 90, 10, null]);
    });

    test('a rep bound fills the same bound below', () {
      final id = at(0).id;
      draft.setRepBound(id, at(0).sets.first.id, 15, max: true);
      expect(at(0).sets.last.targets.repsMax, 15);
      expect(at(0).sets.last.targets.repsMin, 8);
    });

    test('an undo puts the set back in its place', () {
      final set = at(0).sets.first;
      final undo = draft.removeSet(at(0).id, set.id);
      undo();
      undo();
      expect(draft.isDirty.value, isFalse);
      // The message can outlive the editor.
      draft.dispose();
      expect(undo, returnsNormally);
    });

    test('undo after a replacement does not bring back old targets', () {
      final undo = draft.removeSet(at(0).id, at(0).sets.first.id);
      draft.replaceExercise(at(0).id, plank);
      undo();
      expect(at(0).sets, hasLength(2));
      expect(at(0).sets.first.targets, const SetTargets());
    });

    test('supersets sit together, and a group of one dissolves', () {
      final [a, _, c] = [for (final e in draft.exercises) e.id];
      draft.groupSuperset({a, c});
      expect(
        [for (final e in draft.exercises) e.exercise],
        [bench, plank, squat],
      );
      expect(at(0).supersetGroup, isNotNull);
      expect(at(0).supersetGroup, at(1).supersetGroup);
      expect(at(2).supersetGroup, isNull);
      draft.leaveSuperset(c);
      expect(draft.exercises.every((e) => e.supersetGroup == null), isTrue);
    });

    test('removing partners in the sheet releases them', () {
      final [a, b, c] = [for (final e in draft.exercises) e.id];
      draft.groupSuperset({a, b, c});
      draft.groupSuperset({a, b});
      expect(at(0).supersetGroup, at(1).supersetGroup);
      expect(at(2).supersetGroup, isNull);
      draft.groupSuperset({a});
      expect(draft.exercises.every((e) => e.supersetGroup == null), isTrue);
    });

    test('replacing keeps targets only for the same inputs', () {
      final id = at(0).id;
      draft.replaceExercise(id, squat);
      expect(at(0).sets.first.targets.repsMin, 8);
      draft.replaceExercise(id, plank);
      expect(at(0).sets, hasLength(2));
      expect(at(0).sets.first.targets, const SetTargets());
    });

    test('replacing clears targets if the types share only the inputs', () {
      // Added weight and assistance use the same inputs as a lifted weight.
      final id = at(0).id;
      expect(weightedPullUp.type.fields, bench.type.fields);
      draft.replaceExercise(id, weightedPullUp);
      expect(at(0).sets.first.targets, const SetTargets());
    });

    test('cleared sets get new IDs, so the inputs drop their text', () {
      final id = at(0).id;
      List<String> ids() => [for (final s in at(0).sets) s.id];
      final before = ids();
      draft.replaceExercise(id, squat);
      expect(ids(), before);
      draft.replaceExercise(id, plank);
      expect(ids().toSet().intersection(before.toSet()), isEmpty);
    });

    test('a new exercise repeats its last session', () {
      final session = [
        makeSet(kg: 20, reps: 10, type: SetType.warmup),
        makeSet(kg: 60, reps: 8),
        makeSet(kg: 60, reps: 6),
      ];
      draft.addExercises(
        [pushUp, weightedPullUp],
        lastSessions: {weightedPullUp.id: session},
      );
      expect(at(3).sets, hasLength(3));
      expect(at(3).sets.every((s) => s.targets == const SetTargets()), isTrue);
      expect(at(4).sets.map((s) => s.type), session.map((s) => s.type));
      List<(double?, int?, int?)> targets() => [
        for (final RoutineSet(:targets) in at(4).sets)
          (targets.weightKg, targets.repsMin, targets.repsMax),
      ];
      expect(targets(), [(20, 10, 10), (60, 8, 8), (60, 6, 6)]);
      draft.setValue(at(4).id, at(4).sets[1].id, SetField.weight, 70);
      expect(targets(), [(20, 10, 10), (70, 8, 8), (60, 6, 6)]);
      // "Add set" copies on purpose.
      draft.addSet(at(4).id);
      expect(targets().last, (60, 6, 6));
      // The exercise without history still fills its later sets.
      draft.setValue(at(3).id, at(3).sets.first.id, SetField.reps, 15);
      expect(at(3).sets.last.targets.repsMax, 15);
    });

    test('a saved routine keeps its targets, and history stops the flow', () {
      final detail = makeRoutine({bench: 2, squat: 2});
      draft = RoutineDraft(detail, done: [bench.id]);
      expect(draft.detail, detail);
      for (final i in [0, 1]) {
        draft.setValue(at(i).id, at(i).sets.first.id, SetField.weight, 80);
      }
      expect(at(0).sets.last.targets.weightKg, isNull);
      expect(at(1).sets.last.targets.weightKg, 80);
    });

    test('a replacement with history brings its own sets', () {
      final id = at(0).id;
      final undo = draft.removeSet(id, at(0).sets.first.id);
      final session = [makeSet(kg: 100, reps: 5), makeSet(kg: 90, reps: 5)];
      draft.replaceExercise(id, squat, lastSession: session);
      expect(at(0).sets.map((s) => s.targets.weightKg), [100, 90]);
      expect(draft.usesRepRange(id), isFalse);
      undo();
      expect(at(0).sets, hasLength(2));
      // The same exercise again is no replacement.
      final before = at(0);
      draft.replaceExercise(id, squat, lastSession: [makeSet(kg: 1, reps: 1)]);
      expect(at(0), before);
    });

    test('a failed query counts as no history', () async {
      final env = await createEnv();
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 60, reps: 5)]),
      ]);
      expect((await loadLastSessions(env.active, [bench.id])).keys, [bench.id]);
      expect(await loadLastSessions(_BrokenRepository(), [bench.id]), isEmpty);
    });

    test('ranges, supersets, rest and notes survive a save', () async {
      final env = await createEnv();
      final [a, b, _] = [for (final e in draft.exercises) e.id];
      draft
        ..groupSuperset({a, b})
        ..setRest(a, 0)
        ..setNote(b, ' Go deep ');
      final id = await env.routines.save(draft.result);
      final loaded = (await env.routines.getDetail(id))!;
      expect(loaded.exercises[0].sets.first.targets.hasRepRange, isTrue);
      expect(loaded.exercises[0].supersetGroup, isNotNull);
      expect(
        loaded.exercises[1].supersetGroup,
        loaded.exercises[0].supersetGroup,
      );
      expect(loaded.exercises[0].restSeconds, 0);
      expect(loaded.exercises[1].notes, 'Go deep');
      // A reload starts clean.
      final again = RoutineDraft(loaded)..setName(loaded.routine.name);
      expect(again.isDirty.value, isFalse);
    });
  });

  group('drag and drop', () {
    RoutineSummary routine(String id, [String? folder]) =>
        RoutineSummary(routine: Routine(id: id, name: id, folderId: folder));
    const open = RoutineFolder(id: 'A', name: 'A');
    const closed = RoutineFolder(id: 'B', name: 'B', isExpanded: false);
    const empty = RoutineFolder(id: 'C', name: 'C');
    final routines = [
      routine('a1', 'A'),
      routine('a2', 'A'),
      routine('b1', 'B'),
      routine('x'),
      routine('y'),
    ];
    // 0 A, 1 a1, 2 a2, 3 B (closed), 4 C, 5 empty, 6 loose, 7 x, 8 y
    final rows = buildRoutineRows([open, closed, empty], routines);
    // Indexes count without the dragged row.
    RoutineDrop? drop(int from, int to) => resolveDrop(rows, from, to);

    test('rows list folders first and hide closed content', () {
      expect(rows, hasLength(9));
      expect((rows[3] as FolderHeaderRow).count, 1);
      expect(rows[5], isA<EmptyFolderRow>());
      expect((rows[6] as FolderHeaderRow).folder, isNull);
      expect(buildRoutineRows([], routines.sublist(3)), hasLength(2));
    });

    test('the header above decides the folder', () {
      expect(drop(7, 1), (folderId: 'A', position: 0));
      expect(drop(7, 2), (folderId: 'A', position: 1));
      expect(drop(7, 3), (folderId: 'A', position: 2));
      expect(drop(7, 5), (folderId: 'C', position: 0));
      expect(drop(7, 6), (folderId: 'C', position: 0));
      expect(drop(1, 8), (folderId: null, position: 2));
    });

    test('a closed folder takes the routine at its end', () {
      expect(drop(7, 4), (folderId: 'B', position: 1));
    });

    test('a drop above everything lands in the first folder', () {
      expect(drop(7, 0), (folderId: 'A', position: 0));
    });

    test('reorders within a folder, and ignores no-ops', () {
      expect(drop(7, 8), (folderId: null, position: 1));
      expect(drop(7, 7), isNull);
      expect(drop(1, 0), isNull);
    });

    test('works without folders', () {
      final flat = buildRoutineRows([], routines.sublist(3));
      expect(resolveDrop(flat, 1, 0), (folderId: null, position: 0));
      expect(resolveDrop(flat, 0, 1), (folderId: null, position: 1));
    });

    test('the preview equals the stored order', () async {
      final env = await createEnv();
      final f = await env.routines.createFolder('F');
      for (final id in ['1', '2', '3']) {
        await env.routines.save(
          makeRoutine({bench: 1}, id: id, folderId: id == '1' ? f : null),
        );
      }
      final before = await env.routines.watchRoutines().first;
      final target = (folderId: f, position: 0);
      final shown = applyDrop(before, '3', target);
      await env.routines.moveRoutine('3', folderId: f, position: 0);
      final after = await env.routines.watchRoutines().first;
      List<String> inFolder(List<RoutineSummary> all, String? id) => [
        for (final r in all)
          if (r.routine.folderId == id) r.routine.id,
      ];
      expect(inFolder(shown, f), ['3', '1']);
      expect(inFolder(shown, f), inFolder(after, f));
      expect(inFolder(shown, null), inFolder(after, null));
    });
  });

  group('estimate', () {
    test('counts one rest per superset round and none before a drop set', () {
      RoutineExercise item(String id, {int? group, SetType? second}) =>
          RoutineExercise(
            id: id,
            exercise: plank,
            supersetGroup: group,
            sets: [
              const RoutineSet(id: '1', targets: SetTargets(durationS: 30)),
              RoutineSet(
                id: '2',
                type: second ?? SetType.normal,
                targets: const SetTargets(durationS: 30),
              ),
            ],
          );
      int estimate(List<RoutineExercise> all) =>
          estimateRoutineSeconds(all, defaultRest: 100);
      const base = 45 + 60;
      expect(estimate([item('a')]), base + 200);
      expect(estimate([item('a', second: SetType.drop)]), base + 100);
      expect(
        estimate([item('a', group: 0), item('b', group: 0)]),
        2 * base + 200,
      );
      expect(estimate([]), 0);
    });
  });

  group('text', () {
    const f = Formatters();
    test('targets of each input', () {
      String? text(ExerciseType type, SetTargets t) => targetText(type, t, f);
      expect(
        text(
          ExerciseType.weightReps,
          const SetTargets(weightKg: 60, repsMin: 8, repsMax: 12),
        ),
        '60 kg × 8–12 reps',
      );
      expect(
        text(
          ExerciseType.assistedBodyweight,
          const SetTargets(weightKg: 20, repsMin: 8, repsMax: 8),
        ),
        '−20 kg × 8 reps',
      );
      expect(
        text(
          ExerciseType.weightDistance,
          const SetTargets(weightKg: 60, distanceM: 20),
        ),
        '60 kg × 20 m',
      );
      expect(
        text(ExerciseType.duration, const SetTargets(durationS: 90)),
        '1:30',
      );
      expect(text(ExerciseType.weightReps, const SetTargets()), isNull);
    });

    test('joins equal neighbours only', () {
      const t = SetTargets(repsMin: 5, repsMax: 5);
      final groups = groupSets(const [
        RoutineSet(id: '1', type: SetType.warmup, targets: t),
        RoutineSet(id: '2', targets: t),
        RoutineSet(id: '3', targets: t),
        RoutineSet(id: '4'),
      ]);
      expect([for (final g in groups) g.count], [1, 2, 1]);
    });

    test('relative days follow the calendar, not 24 hours', () {
      final today = epochDayOf(DateTime(2025, 6, 2, 1));
      String day(DateTime d) => relativeDay(d, today, f);
      expect(day(DateTime(2025, 6, 2)), 'Today');
      expect(day(DateTime(2025, 6, 1, 23)), 'Yesterday');
      expect(day(DateTime(2025, 5, 28)), '5 days ago');
      expect(day(DateTime(2025, 1, 5)), '5 Jan 2025');
    });
  });
}
