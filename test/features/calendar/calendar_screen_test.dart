import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/features/calendar/widgets/month_view.dart';
import 'package:yakada/features/history/presentation/workout_detail_screen.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

Finder cell(DateTime date) =>
    find.byKey(ValueKey('day_${epochDayOf(date)}')).hitTestable();

void main() {
  Future<void> log(TestEnv env, String title, DateTime at) => env.logWorkout(
    [
      makeItem(plank, [makeSet(seconds: 30)]),
    ],
    title: title,
    startedAt: at,
  );

  test('weekday letters follow the first weekday', () {
    expect(weekdayLetters(DateTime.monday).join(), 'MTWTFSS');
    expect(weekdayLetters(DateTime.sunday).join(), 'SMTWTFS');
  });

  testWidgets('a day opens its workout, or a chooser for several', (
    tester,
  ) async {
    await pumpApp(
      tester,
      initialLocation: Routes.calendar,
      prepare: (env) async {
        await log(env, 'Morning', DateTime(2025, 5, 6, 7));
        await log(env, 'Evening', DateTime(2025, 5, 6, 19));
        await log(env, 'Single', DateTime(2025, 6, 1, 9));
      },
    );
    await tester.tap(cell(DateTime(2025, 6, 1)));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailScreen), findsOneWidget);
    expect(find.text('Single'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('May 2025'), findsOneWidget);
    expect(find.text('2 workouts'), findsOneWidget);
    await tester.tap(cell(DateTime(2025, 5, 6)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Evening'));
    await tester.pumpAndSettle();
    expect(find.byType(WorkoutDetailScreen), findsOneWidget);
    expect(find.text('Evening'), findsOneWidget);
  });

  testWidgets('years lead to a year, and a year to a month', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.calendar,
      prepare: (env) async {
        await log(env, 'Old', DateTime(2023, 3, 10, 9));
        await log(env, 'New', DateTime(2025, 6, 1, 9));
      },
    );
    await tester.tap(find.text('All years'));
    await tester.pumpAndSettle();
    expect(find.text('2024'), findsOneWidget);
    expect(find.text('0 training days'), findsOneWidget);
    await tester.tap(find.text('2023'));
    await tester.pumpAndSettle();
    expect(find.text('1 training day'), findsOneWidget);
    await tester.tap(find.text('Mar'));
    await tester.pumpAndSettle();
    expect(find.text('March 2023'), findsOneWidget);
    expect(find.text('Old'), findsOneWidget);
    // Nothing lies before the first workout.
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Previous month'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('June 2025'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
  });

  testWidgets('an empty calendar shows the current month', (tester) async {
    await pumpApp(tester, initialLocation: Routes.calendar);
    expect(find.text('June 2025'), findsOneWidget);
    expect(find.text('No workouts this month'), findsOneWidget);
    expect(find.text('0 weeks'), findsNWidgets(2));
  });
}
