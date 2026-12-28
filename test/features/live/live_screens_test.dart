import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/live_state.dart';
import 'package:yakada/features/live/application/live_workout_controller.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/presentation/finish_workout_screen.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';
import 'package:yakada/features/live/presentation/workout_summary_screen.dart';
import 'package:yakada/features/live/widgets/keyboard_bar.dart';
import 'package:yakada/features/live/widgets/set_row.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  /// Opens the logger above Home with [items] in the active workout.
  Future<TestEnv> openLogger(
    WidgetTester tester,
    List<WorkoutExercise> items, {
    AppSettings settings = const AppSettings(),
  }) async {
    final env = await pumpApp(
      tester,
      settings: settings,
      prepare: (env) async {
        await env.active.startEmpty();
        final placed = [
          for (final (i, e) in items.indexed)
            e.copyWith(
              position: i,
              sets: [
                for (final (j, s) in e.sets.indexed) s.copyWith(position: j),
              ],
            ),
        ];
        await env.active.upsertExercises(placed);
        await env.active.upsertSets({for (final e in placed) e.id: e.sets});
      },
    );
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
    return env;
  }

  LiveState live(TestEnv env) => env.container.read(liveWorkoutProvider).value!;

  Finder row(String id) =>
      find.byWidgetPredicate((w) => w is SetRow && w.setId == id);
  Finder input(String id, int index) =>
      find.descendant(of: row(id), matching: find.byType(TextField)).at(index);
  Finder checkOf(String id) => find.descendant(
    of: row(id),
    matching: find.bySemanticsLabel('Set complete'),
  );
  Future<void> focus(WidgetTester tester, Finder field) async {
    await tester.tapAt(tester.getCenter(field));
    await tester.pumpAndSettle();
  }

  /// The timer outlives the widgets, so stop it before the test ends.
  Future<void> stopRest(WidgetTester tester, TestEnv env) async {
    env.container.read(restTimerProvider.notifier).skip();
    await tester.pump(const Duration(seconds: 5));
  }

  String textOf(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!.text;

  testWidgets('a check fills placeholders, tints, and starts the rest', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(
          id: 'a',
          done: false,
          targets: const SetTargets(weightKg: 80, repsMin: 8, repsMax: 12),
        ),
      ]),
    ]);
    expect(find.text('8–12'), findsOneWidget);
    await tester.tap(checkOf('a'));
    await tester.pumpAndSettle();
    expect(textOf(tester, input('a', 0)), '80');
    expect(textOf(tester, input('a', 1)), '8');
    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsNothing);
    expect(live(env).completedSets, 1);
    semantics.dispose();
  });

  testWidgets('a blocked check moves the focus to the missing value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', kg: 60, done: false)]),
    ]);
    await tester.tap(checkOf('a'));
    await tester.pumpAndSettle();
    expect(live(env).completedSets, 0);
    expect(tester.widget<TextField>(input('a', 1)).focusNode!.hasFocus, isTrue);
    semantics.dispose();
  });

  testWidgets('a keystroke builds no set row', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', done: false),
        makeSet(id: 'b', done: false),
      ]),
    ]);
    await focus(tester, input('a', 0));
    final built = <String>[];
    SetRow.debugOnBuild = built.add;
    addTearDown(() => SetRow.debugOnBuild = null);
    await tester.enterText(input('a', 0), '102.5');
    await tester.pump();
    expect(live(env).sets['a']!.values.weightKg, 102.5);
    expect(built, isEmpty);
    expect(
      tester.widget<TextField>(input('b', 0)).decoration!.hintText,
      '102.5',
    );
    env.container
        .read(liveWorkoutProvider.notifier)
        .setType('b', SetType.warmup);
    await tester.pump();
    expect(built, ['b'], reason: 'Other changes build only their row.');
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('Next walks the inputs, and the keyboard hides no row', (
    tester,
  ) async {
    await openLogger(tester, [
      for (var i = 0; i < 4; i++)
        makeItem(bench, [
          makeSet(id: '$i-a', done: false),
          makeSet(id: '$i-b', done: false),
        ]),
    ]);
    await focus(tester, input('0-a', 0));
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    for (var i = 1; i < 16; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      final field = input('${i ~/ 4}-${i % 4 < 2 ? 'a' : 'b'}', i % 2);
      expect(
        tester.widget<TextField>(field).focusNode!.hasFocus,
        isTrue,
        reason: 'step $i',
      );
      expect(
        tester.getRect(field).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(KeyboardBar)).top),
        reason: 'step $i',
      );
    }
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.byType(KeyboardBar), findsNothing);
  });

  testWidgets('the keyboard bar shows plates for barbells only', (
    tester,
  ) async {
    await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', kg: 85, reps: 5, done: false)]),
      makeItem(sledPush, [makeSet(id: 'b', kg: 85, done: false)]),
    ]);
    await focus(tester, input('a', 0));
    expect(find.text('25 + 5 + 2.5'), findsOneWidget);
    await focus(tester, input('b', 0));
    expect(find.byType(KeyboardBar), findsOneWidget);
    expect(find.text('25 + 5 + 2.5'), findsNothing);
  });

  testWidgets('the plate sheet applies a new weight', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', kg: 60, reps: 5, done: false)]),
    ]);
    await focus(tester, input('a', 0));
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      ),
      '100',
    );
    await tester.pump();
    await tester.tap(find.text('Use this weight'));
    await tester.pumpAndSettle();
    expect(live(env).sets['a']!.values.weightKg, 100);
    expect(textOf(tester, input('a', 0)), '100');
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('a swipe deletes a set, and Undo restores it', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', kg: 60, reps: 5, done: false),
        makeSet(id: 'b', kg: 70, reps: 5, done: false),
      ]),
    ]);
    await tester.drag(row('a'), const Offset(-380, 0));
    await tester.pumpAndSettle();
    expect(live(env).sets.keys, ['b']);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(live(env).exercises.values.single.setIds, ['a', 'b']);
    expect(textOf(tester, input('a', 0)), '60');
  });

  testWidgets('a unit switch converts the shown values', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', kg: 100, reps: 5, done: false)]),
    ]);
    await env.container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(weightUnit: WeightUnit.lb));
    await tester.pumpAndSettle();
    expect(textOf(tester, input('a', 0)), '220.46');
    expect(find.text('LB'), findsOneWidget);
    expect(live(env).sets['a']!.values.weightKg, 100);
  });

  testWidgets('a swipe down minimises, and the bar resumes', (tester) async {
    await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', done: false)]),
    ]);
    final title = find.text('Evening workout');
    // A short drag springs back.
    await tester.timedDrag(
      title,
      const Offset(0, 60),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
    await tester.timedDrag(
      title,
      const Offset(0, 400),
      const Duration(milliseconds: 500),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsNothing);
    await tester.tap(find.text('Evening workout'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
  });

  testWidgets('Finish needs a completed set', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', done: false)]),
    ]);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('No completed sets'), findsOneWidget);
    await tester.tap(find.text('Keep training'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
    expect(await env.active.load(), isNotNull);
  });

  testWidgets('finish drops open sets, saves, and shows the summary', (
    tester,
  ) async {
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', kg: 60, reps: 5),
        makeSet(id: 'b', done: false),
      ]),
    ]);
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop it and finish'));
    await tester.pumpAndSettle();
    expect(find.byType(FinishWorkoutScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Heavy bench');
    await tester.tap(find.text('Save workout'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutSummaryScreen), findsOneWidget);
    expect(find.text('Heavy bench'), findsOneWidget);
    expect(find.text('Your first workout is saved.'), findsOneWidget);
    expect(await env.active.load(), isNull);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen, skipOffstage: false), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('discard asks first, then closes the logger', (tester) async {
    final env = await openLogger(tester, []);
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsNothing);
    expect(find.text('Evening workout'), findsNothing);
    expect(await env.active.load(), isNull);
  });

  testWidgets('a superset check scrolls to the partner', (tester) async {
    final semantics = tester.ensureSemantics();
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', kg: 60, reps: 5, done: false),
      ], superset: 0),
      for (var i = 0; i < 8; i++)
        makeItem(squat, [makeSet(id: 'x$i', done: false)]),
      makeItem(pushUp, [makeSet(id: 'z', reps: 9, done: false)], superset: 0),
    ]);
    expect(row('z'), findsNothing);
    await tester.tap(checkOf('a'));
    await tester.pumpAndSettle();
    expect(row('z').hitTestable(), findsOneWidget);
    await stopRest(tester, env);
    semantics.dispose();
  });

  testWidgets('the summary of an unknown workout explains itself', (
    tester,
  ) async {
    await pumpApp(tester, initialLocation: Routes.workoutSummary('nope'));
    expect(find.text('Workout not found'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('the logger without a workout explains itself', (tester) async {
    await pumpApp(tester, initialLocation: Routes.live);
    expect(find.text('No workout in progress'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
