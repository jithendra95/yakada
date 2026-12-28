import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/features/history/presentation/workout_detail_screen.dart';
import 'package:yakada/features/history/presentation/workout_edit_screen.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late String id;

  /// Opens the home tab, then the second of two bench workouts.
  Future<TestEnv> open(
    WidgetTester tester,
    String Function(String id) route,
  ) async {
    final env = await pumpApp(
      tester,
      prepare: (env) async {
        await env.logWorkout([
          makeItem(bench, [makeSet(kg: 80, reps: 5)]),
        ], startedAt: DateTime(2025, 5, 20, 9));
        id = await env.logWorkout(
          [
            makeItem(bench, [makeSet(kg: 100, reps: 5)]),
          ],
          startedAt: DateTime(2025, 5, 27, 9),
          title: 'Heavy bench',
        );
      },
    );
    final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
    unawaited(router.push(route(id)));
    await tester.pumpAndSettle();
    return env;
  }

  Finder weightField() => find.descendant(
    of: find.byType(MetricInputField).first,
    matching: find.byType(TextField),
  );

  for (final path in ['/workouts/nope', '/workouts/nope/edit']) {
    testWidgets('$path shows that the workout is missing', (tester) async {
      await pumpApp(tester, initialLocation: path);
      expect(find.text('Workout not found'), findsOneWidget);
      await tester.tap(find.text('Go back'));
      await tester.pumpAndSettle();
      expect(find.text('Log your first workout'), findsOneWidget);
    });
  }

  testWidgets('an edit refreshes the detail, totals, and records', (
    tester,
  ) async {
    final env = await open(tester, Routes.workoutDetail);
    expect(find.text('4 records'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit workout'));
    await tester.pumpAndSettle();
    await tester.enterText(weightField(), '70');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(WorkoutEditScreen), findsNothing);
    expect(find.text('70 kg × 5'), findsOneWidget);
    expect(find.text('350 kg'), findsOneWidget);
    expect(find.text('4 records'), findsNothing);
    expect((await env.workouts.getDetail(id))!.workout.recordCount, 0);
  });

  testWidgets('an invalid set blocks the save and shows why', (tester) async {
    final env = await open(tester, Routes.workoutEdit);
    await tester.enterText(weightField(), '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the weight of this set.'), findsOneWidget);
    expect(
      tester
          .widget<MetricInputField>(find.byType(MetricInputField).first)
          .hasError,
      isTrue,
    );
    final stored = (await env.workouts.getDetail(id))!;
    expect(stored.exercises.single.sets.single.values.weightKg, 100);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    await open(tester, Routes.workoutEdit);
    await tester.enterText(weightField(), '70');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutEditScreen), findsOneWidget);

    await tester.enterText(weightField(), '100');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutEditScreen), findsNothing);
  });

  testWidgets('a swiped set comes back with undo', (tester) async {
    await open(tester, Routes.workoutEdit);
    await tester.tap(find.text('Add set'));
    await tester.pumpAndSettle();
    expect(find.byType(SetGrid), findsNWidgets(3)); // The header is one.
    await tester.drag(find.text('2'), const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.byType(SetGrid), findsNWidgets(2));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byType(SetGrid), findsNWidgets(3));
  });

  testWidgets('a delete returns to the list without the workout', (
    tester,
  ) async {
    final env = await open(tester, Routes.workoutDetail);
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailScreen), findsNothing);
    expect(find.text('Heavy bench'), findsNothing);
    expect(await env.workouts.count(), 1);
  });
}
