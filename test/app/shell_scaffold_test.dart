import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/app/shell_scaffold.dart';
import 'package:yakada/features/history/widgets/workout_card.dart';
import 'package:yakada/features/live/application/live_events.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';
import 'package:yakada/features/live/presentation/minimised_workout_bar.dart';
import 'package:yakada/features/routines/widgets/routine_card.dart';
import 'package:yakada/shared/shared.dart';

import '../helpers/fixtures.dart';
import '../helpers/pump_app.dart';
import '../helpers/test_env.dart';

void main() {
  final bar = find.byType(MinimisedWorkoutBar);
  final card = find.descendant(of: bar, matching: find.byType(ClipRRect));
  final tabBar = find.byType(NavigationBar);

  /// Opens a tab with the logger minimised.
  Future<TestEnv> pumpMinimised(
    WidgetTester tester, {
    String tab = Routes.home,
    Future<void> Function(TestEnv env)? prepare,
  }) async {
    final env = await pumpApp(
      tester,
      initialLocation: tab,
      prepare: (env) async {
        await prepare?.call(env);
        await env.active.startEmpty();
      },
    );
    // Only a start on Home opens the logger.
    final logger = find.byType(LiveWorkoutScreen);
    if (logger.evaluate().isNotEmpty) {
      Navigator.of(tester.element(logger)).pop();
      await tester.pumpAndSettle();
    }
    return env;
  }

  void enableAnimations(WidgetTester tester) =>
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();

  Future<void> logMany(TestEnv env) async {
    for (var i = 0; i < 8; i++) {
      await env.logWorkout([
        makeItem(bench, [makeSet(id: 's$i', kg: 60, reps: 5)], id: 'i$i'),
      ], title: 'Log $i');
    }
  }

  Future<void> saveMany(TestEnv env) async {
    for (var i = 0; i < 12; i++) {
      await env.routines.save(
        makeRoutine({bench: 1}, id: 'r$i', name: 'Routine $i'),
      );
    }
  }

  testWidgets('the card floats above the tab bar', (tester) async {
    await pumpMinimised(tester);
    final rect = tester.getRect(card);
    expect(rect.left, greaterThan(Gap.s));
    expect(rect.right, lessThan(390 - Gap.s));
    expect(rect.bottom, lessThan(tester.getTopLeft(tabBar).dy - Gap.xs));
    // The page reaches below the card.
    expect(
      tester.getBottomLeft(find.byType(Scrollable).first).dy,
      greaterThan(rect.bottom),
    );
  });

  for (final scale in [1.0, 2.0]) {
    final pages = <String, (Finder, Future<void> Function(TestEnv)?)>{
      Routes.home: (find.byType(WorkoutCard), logMany),
      Routes.workout: (find.byType(RoutineCard), saveMany),
      Routes.profile: (find.byType(StatTile), null),
    };
    for (final MapEntry(key: tab, value: (last, prepare)) in pages.entries) {
      testWidgets('$tab scrolls clear of the card at text scale $scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpMinimised(tester, tab: tab, prepare: prepare);
        for (var i = 0; i < 6; i++) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -900),
          );
          await tester.pumpAndSettle();
        }
        expect(
          tester.getBottomLeft(last.last).dy,
          lessThanOrEqualTo(tester.getTopLeft(card).dy),
        );
      });
    }
  }

  testWidgets('the first-run page scrolls clear of the card', (tester) async {
    usePhoneSize(tester);
    await pumpMinimised(tester);
    tester.view.physicalSize = const Size(390, 420);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(AppCard).last).dy,
      lessThanOrEqualTo(tester.getTopLeft(card).dy),
    );
  });

  testWidgets('a snack bar shows above the card', (tester) async {
    await pumpMinimised(tester);
    ScaffoldMessenger.of(
      tester.element(bar),
    ).showSnackBar(const SnackBar(content: Text('Hello')));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('Hello')).dy,
      lessThan(tester.getTopLeft(card).dy),
    );
  });

  testWidgets('without a workout, only the tab bar pads the page', (
    tester,
  ) async {
    await pumpApp(tester, initialLocation: Routes.profile);
    expect(card, findsNothing);
    expect(tester.getSize(bar).height, 0);
    final padding = MediaQuery.paddingOf(
      tester.element(find.byType(StatTile, skipOffstage: false).first),
    );
    // One pixel belongs to the divider.
    expect(padding.bottom, tester.getSize(tabBar).height + 1);
  });

  testWidgets('a swipe up opens the logger', (tester) async {
    await pumpMinimised(tester);
    await tester.fling(card, const Offset(0, -80), 1000);
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
  });

  testWidgets('the card slides in, and keeps its content while it leaves', (
    tester,
  ) async {
    final env = await pumpApp(tester);
    enableAnimations(tester);
    await tester.pump();

    /// The distinct offsets of the card until [done].
    Future<Set<double>> track(bool Function() done) async {
      final tops = <double>{};
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 20));
        if (card.evaluate().isEmpty) continue;
        tops.add(tester.getTopLeft(card).dy);
        expect(find.text('Evening workout'), findsOneWidget);
      }
      expect(done(), isTrue);
      return tops;
    }

    await env.active.startEmpty();
    final entry = await track(
      () => card.evaluate().isNotEmpty && !tester.hasRunningAnimations,
    );
    expect(entry.length, greaterThan(3));

    await tester.tap(find.byTooltip('Discard workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    final exit = await track(() => card.evaluate().isEmpty);
    expect(exit.length, greaterThan(3));
    expect(tester.getSize(bar).height, 0);
    await tester.pumpAndSettle();
  });

  testWidgets('rest states cross-fade at one height and leave the tabs alone', (
    tester,
  ) async {
    final env = await pumpMinimised(tester);
    enableAnimations(tester);
    await tester.pump();
    final height = tester.getSize(card).height;
    final rebuilt = <Type>{};
    debugOnRebuildDirtyWidget = (e, _) => rebuilt.add(e.widget.runtimeType);
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    final workout = (await env.active.load())!.workout;
    env.container
        .read(restTimerProvider.notifier)
        .start(workoutId: workout.id, workoutExerciseId: 'x', seconds: 90);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Rest 1:30'), findsOneWidget);
    expect(tester.getSize(card).height, height);
    env.advance(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 1010));
    expect(find.text('Rest 1:29'), findsOneWidget);

    env.container.read(restTimerProvider.notifier).skip();
    env.container.read(liveEventProvider.notifier).state = const RestOverEvent(
      exerciseName: 'Bench',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Rest is over'), findsOneWidget);
    expect(find.text('Rest 1:29'), findsOneWidget);
    expect(tester.getSize(card).height, height);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Rest 1:29'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Rest is over'), findsNothing);
    expect(tester.getSize(card).height, height);

    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, contains(MinimisedWorkoutBar));
    expect(rebuilt, isNot(contains(ShellScaffold)));
    expect(rebuilt.map((t) => '$t'), isNot(contains('HomeScreen')));
  });
}
