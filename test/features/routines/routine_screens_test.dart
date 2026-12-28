import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';
import 'package:yakada/features/routines/presentation/routine_editor_screen.dart';
import 'package:yakada/features/routines/presentation/workout_tab_screen.dart';
import 'package:yakada/features/routines/widgets/editor_exercise_card.dart';
import 'package:yakada/features/routines/widgets/routine_card.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('builds a routine with the picker and saves it', (tester) async {
    final env = await pumpApp(tester, initialLocation: Routes.workout);
    expect(find.text('No routines yet'), findsOneWidget);
    await tester.tap(find.text('New routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Leg day');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least one exercise.'), findsOneWidget);

    await tester.tap(find.text('Add exercises'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ExerciseTile, squat.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 exercise'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(MetricInputField).first, '100');
    await tester.tap(find.text('Rep range'));
    await tester.pumpAndSettle();
    // The typed weight survives the rebuild, and reps now has two inputs.
    // It also fills the two sets below.
    expect(find.text('100'), findsNWidgets(3));
    await tester.enterText(find.byType(MetricInputField).at(1), '5');
    await tester.enterText(find.byType(MetricInputField).at(2), '8');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(RoutineCard), findsOneWidget);
    final id = tester.widget<RoutineCard>(find.byType(RoutineCard)).summary;
    final saved = (await env.routines.getDetail(id.routine.id))!;
    expect(saved.routine.name, 'Leg day');
    expect(
      saved.exercises.single.sets.first.targets,
      const SetTargets(weightKg: 100, repsMin: 5, repsMax: 8),
    );
  });

  testWidgets('warns about unsaved changes, but not without changes', (
    tester,
  ) async {
    Future<void> open() async {
      await tester.tap(find.byTooltip('Options for Push day'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
    }

    final env = await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare: (env) => env.routines.save(makeRoutine({bench: 2})),
    );
    await open();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(RoutineEditorScreen), findsNothing);

    await open();
    await tester.enterText(find.byType(MetricInputField).first, '70');
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('70'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(RoutineEditorScreen), findsNothing);
    final kept = (await env.routines.getDetail('r1'))!;
    expect(kept.exercises.first.sets.first.targets.weightKg, isNull);
  });

  testWidgets('a swipe deletes a set and Undo restores it', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.routineEdit('r1'),
      prepare: (env) => env.routines.save(makeRoutine({plank: 2})),
    );
    await tester.enterText(find.byType(MetricInputField).first, '130');
    // Swipes start on an input most of the time, so it must not block them.
    await tester.drag(
      find.byType(MetricInputField).first,
      const Offset(-600, 0),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(MetricInputField), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(MetricInputField), findsNWidgets(2));
    // The set returns with the text from just before the swipe.
    expect(find.text('1:30'), findsNWidgets(2));
    // A tap still focuses the input and opens the keyboard.
    await tester.tapAt(tester.getCenter(find.byType(MetricInputField).last));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('45');
    await tester.pump();
    expect(find.text('0:45'), findsOneWidget);
  });

  testWidgets('typed targets survive scrolling away and back', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.routineEdit('r1'),
      prepare:
          (env) => env.routines.save(
            makeRoutine({bench: 5, squat: 5, plank: 5, pullUp: 5, pushUp: 5}),
          ),
    );
    await tester.enterText(find.byType(MetricInputField).first, '77');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView);
    await tester.fling(list, const Offset(0, -3000), 5000);
    await tester.pumpAndSettle();
    expect(find.text('77', skipOffstage: false), findsNothing);
    await tester.fling(list, const Offset(0, 3000), 5000);
    await tester.pumpAndSettle();
    expect(find.text('77'), findsWidgets);
  });

  testWidgets('"Today" turns into "Yesterday" when the app resumes', (
    tester,
  ) async {
    for (final path in [Routes.workout, Routes.routine('r1')]) {
      await tester.pumpWidget(const SizedBox());
      final env = await pumpApp(
        tester,
        initialLocation: path,
        prepare: (env) async {
          await env.routines.save(makeRoutine({bench: 1}));
          await env.logWorkout([
            makeItem(bench, [makeSet(kg: 50, reps: 10)]),
          ], routineId: 'r1');
        },
      );
      expect(find.textContaining('Today'), findsOneWidget, reason: path);
      env.advance(const Duration(days: 1));
      resumeApp();
      await tester.pumpAndSettle();
      expect(find.textContaining('Yesterday'), findsOneWidget, reason: path);
    }
  });

  testWidgets('prefills a routine from a workout', (tester) async {
    late String workoutId;
    await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare:
          (env) async =>
              workoutId = await env.logWorkout([
                makeItem(bench, [makeSet(kg: 62.5, reps: 5)]),
              ], title: 'Evening push'),
    );
    final router = GoRouter.of(tester.element(find.byType(WorkoutTabScreen)));
    unawaited(router.push(Routes.routineNew(fromWorkout: workoutId)));
    await tester.pumpAndSettle();
    expect(find.text('Evening push'), findsOneWidget);
    expect(find.text('62.5'), findsOneWidget);
  });

  testWidgets('an exercise with history fills in its last session', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare:
          (env) => env.logWorkout([
            makeItem(squat, [
              makeSet(kg: 101, reps: 5),
              makeSet(kg: 102, reps: 4),
            ]),
          ]),
    );
    await tester.tap(find.text('New routine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add exercises'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ExerciseTile, squat.name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 exercise'));
    await tester.pumpAndSettle();
    expect(find.byType(MetricInputField), findsNWidgets(4));
    await tester.enterText(find.byType(MetricInputField).first, '120');
    await tester.pumpAndSettle();
    expect(find.text('120'), findsOneWidget);
    expect(find.text('102'), findsOneWidget);
  });

  testWidgets('unknown IDs show a not-found state', (tester) async {
    for (final (path, text) in [
      (Routes.routine('nope'), 'Routine not found'),
      (Routes.routineEdit('nope'), 'Routine not found'),
      (Routes.routineNew(fromWorkout: 'nope'), 'Workout not found'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, initialLocation: path);
      expect(find.text(text), findsOneWidget, reason: path);
    }
  });

  testWidgets('ignores a target folder that no longer exists', (tester) async {
    await pumpApp(tester, initialLocation: Routes.routineNew(folderId: 'gone'));
    await tester.enterText(find.byType(TextField).first, 'Leg day');
    await tester.tap(find.text('Add exercises'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ExerciseTile, squat.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 exercise'));
    await tester.pumpAndSettle();
    final draft =
        tester
            .widget<EditorExerciseCard>(find.byType(EditorExerciseCard))
            .draft;
    expect(draft.result.routine.folderId, isNull);
  });

  testWidgets('a long press drags a routine into a folder', (tester) async {
    late String folder;
    final env = await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare: (env) async {
        folder = await env.routines.createFolder('Block');
        await env.routines.save(makeRoutine({bench: 1}));
      },
    );
    final start = tester.getCenter(find.text('Push day'));
    final target = tester.getCenter(
      find.text('Hold a routine and drag it here'),
    );
    final gesture = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(Offset.lerp(start, target, i / 10)!);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final moved = (await env.routines.getDetail('r1'))!;
    expect(moved.routine.folderId, folder);
    expect(find.text('Block (1)'), findsOneWidget);
    expect(find.text('Hold a routine and drag it here'), findsNothing);
  });

  testWidgets('deleting a folder keeps its routines', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare: (env) async {
        final folder = await env.routines.createFolder('Block');
        await env.routines.save(makeRoutine({bench: 1}, folderId: folder));
      },
    );
    // A closed folder hides its routines.
    await tester.tap(find.text('Block (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(RoutineCard), findsNothing);
    await tester.tap(find.byTooltip('Options for Block'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Block (1)'), findsNothing);
    expect(find.byType(RoutineCard), findsOneWidget);
  });

  testWidgets('a folder opens and closes smoothly', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare: (env) async {
        final folder = await env.routines.createFolder('Block');
        await env.routines.save(makeRoutine({bench: 1}, folderId: folder));
      },
    );
    useMotion(tester);
    await tester.pumpAndSettle();
    double below() => tester.getTopLeft(find.text('No folder (0)')).dy;
    Future<void> toggle() async {
      final start = below();
      await tester.tap(find.text('Block (1)'));
      // The database answers after some event turns.
      for (var i = 0; i < 40 && below() == start; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    final open = below();
    await toggle();
    final closing = below();
    expect(find.byType(RoutineCard), findsNothing);
    await tester.pumpAndSettle();
    final closed = below();
    expect(closing, inExclusiveRange(closed, open));
    await toggle();
    expect(below(), inExclusiveRange(closed, open));
    await tester.pumpAndSettle();
    expect(below(), open);
  });

  testWidgets('a starter routine can be previewed and saved twice', (
    tester,
  ) async {
    await pumpApp(tester, initialLocation: Routes.workout);
    await tester.tap(find.text('Browse starter routines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();
    expect(find.text('Rest well.'), findsOneWidget);
    await tester.tap(find.text('Save to my routines'));
    await tester.pumpAndSettle();
    expect(find.text('Saved Push to your routines.'), findsOneWidget);
    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to my routines'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(RoutineCard), findsNWidgets(2));
  });

  testWidgets('detail shows progress and starts the workout', (tester) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.routine('r1'),
      prepare: (env) async {
        await env.routines.save(makeRoutine({bench: 3}));
        await env.logWorkout([
          makeItem(bench, [makeSet(kg: 50, reps: 10)]),
        ], routineId: 'r1');
      },
    );
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('500 kg'), findsOneWidget);
    expect(find.text('3 × 8–12 reps'), findsOneWidget);
    await tester.tap(find.text('Start routine'));
    // The live clock ticks forever, so do not wait for it to settle.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
    expect((await env.active.load())!.workout.routineId, 'r1');
  });

  testWidgets('deleting from the detail screen returns to the list', (
    tester,
  ) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.workout,
      prepare: (env) => env.routines.save(makeRoutine({bench: 1})),
    );
    await tester.tap(find.text('Push day'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('No routines yet'), findsOneWidget);
    expect(await env.routines.getDetail('r1'), isNull);
  });
}
