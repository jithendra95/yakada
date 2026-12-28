import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/stats/presentation/monthly_report_screen.dart';
import 'package:yakada/features/stats/widgets/weekly_activity_chart.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  Future<void> log(
    TestEnv env,
    DateTime at, {
    Exercise exercise = bench,
    int sets = 2,
  }) => env.logWorkout([
    makeItem(exercise, [
      for (var i = 0; i < sets; i++) makeSet(kg: 100, reps: 5),
    ]),
  ], startedAt: at);

  test('parseMonth accepts yyyy-MM only', () {
    expect(parseMonth('2025-06'), DateTime(2025, 6));
    for (final bad in [null, '', '2025-13', '2025-00', '2025-6', 'x']) {
      expect(parseMonth(bad), isNull, reason: '$bad');
    }
  });

  test('change labels cover zero, new, and very large changes', () {
    expect(changeLabel(12, 10), '+20%');
    expect(changeLabel(5, 10), '−50%');
    expect(changeLabel(0, 10), '−100%');
    expect(changeLabel(5, 0), 'new');
    expect(changeLabel(0, 0), '±0%');
    expect(changeLabel(200, 10), '×20');
  });

  testWidgets('every statistics screen has an empty state', (tester) async {
    await pumpApp(tester, initialLocation: Routes.stats);
    expect(find.text('No trained muscles in this period.'), findsOneWidget);
    final router = GoRouter.of(tester.element(find.text('Statistics')));
    for (final (path, text) in [
      (Routes.statsMuscles, 'No sets in this period'),
      (Routes.statsDistribution, 'No sets in this period'),
      (Routes.statsExercises, 'No exercises in this period'),
      (Routes.statsReport(), 'No workouts in June'),
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget, reason: path);
    }
  });

  testWidgets('the report compares with the month before, if it has data', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialLocation: Routes.statsReport(month: '2025-04'),
      prepare: (env) async {
        await log(env, DateTime(2025, 4, 10));
        await log(env, DateTime(2025, 5, 10));
        await log(env, DateTime(2025, 5, 31, 23), sets: 4);
      },
    );
    expect(find.text('No workouts in March to compare with.'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('3,000 kg'), findsOneWidget);
    expect(find.text('1,000 kg'), findsOneWidget);
    expect(find.text('+200%'), findsNWidgets(2)); // Volume and sets.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('No workouts in June'), findsOneWidget);
    expect(find.text('You trained 2 times in May.'), findsOneWidget);
  });

  testWidgets('the distribution compares with the period before', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialLocation: Routes.statsDistribution,
      prepare: (env) async {
        await log(env, DateTime(2025, 6, 1), exercise: squat);
        await log(env, DateTime(2025, 4, 20));
      },
    );
    // Squats are all legs. The period before had half chest and no legs.
    expect(find.text('100%'), findsWidgets);
    expect(find.text('+100'), findsOneWidget);
    expect(find.text('−50'), findsOneWidget);
    await tester.tap(find.text('3 months'));
    await tester.pumpAndSettle();
    expect(find.text('No sets in the period before.'), findsOneWidget);
  });

  testWidgets('weekly activity switches its metric', (tester) async {
    await pumpWidgetWithEnv(
      tester,
      const SingleChildScrollView(child: WeeklyActivityChart()),
      prepare: (env) => log(env, DateTime(2025, 6, 2, 9)),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 h'), findsOneWidget);
    final axis = [
      for (final t in tester.widgetList<Text>(find.textContaining(' min')))
        t.data,
    ];
    expect(axis.length, greaterThan(2));
    expect(axis.toSet().length, axis.length);
    await tester.tap(find.text('Volume'));
    await tester.pumpAndSettle();
    expect(find.text('1,000 kg'), findsOneWidget);
    await tester.tap(find.text('Reps'));
    await tester.pumpAndSettle();
    expect(find.text('10 reps'), findsOneWidget);
  });

  testWidgets('screens fit a small phone with large text', (tester) async {
    late String id;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      prepare: (env) async {
        await log(env, DateTime(2025, 4, 10));
        await log(env, DateTime(2025, 5, 10), sets: 30);
        id = await env.logWorkout([
          makeItem(weightedPullUp, [
            makeSet(kg: 12.5, reps: 8).copyWith(rpe: () => 8.5),
          ], superset: 1),
          makeItem(running, [
            makeSet(metres: 10550, seconds: 3725),
          ], superset: 1),
        ]);
      },
    );
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
    for (final path in [
      Routes.workoutDetail(id),
      Routes.workoutEdit(id),
      Routes.calendar,
      Routes.stats,
      Routes.statsMuscles,
      Routes.statsDistribution,
      Routes.statsExercises,
      Routes.statsReport(month: '2025-05'),
    ]) {
      unawaited(router.push(path));
      await tester.pumpAndSettle();
      final scrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.vertical,
      );
      await tester.drag(scrollable.first, const Offset(0, -900));
      await tester.pumpAndSettle();
      // Any overflow fails here.
      expect(tester.takeException(), isNull, reason: path);
      router.pop();
      await tester.pumpAndSettle();
    }
  });
}
