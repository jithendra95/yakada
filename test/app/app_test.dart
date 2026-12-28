import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/models/models.dart';
import 'package:yakada/features/calendar/presentation/calendar_screen.dart';
import 'package:yakada/features/exercises/presentation/exercise_detail_screen.dart';
import 'package:yakada/features/exercises/presentation/exercise_form_screen.dart';
import 'package:yakada/features/exercises/presentation/exercise_picker_screen.dart';
import 'package:yakada/features/history/presentation/workout_detail_screen.dart';
import 'package:yakada/features/history/presentation/workout_edit_screen.dart';
import 'package:yakada/features/home/presentation/home_screen.dart';
import 'package:yakada/features/live/presentation/finish_workout_screen.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';
import 'package:yakada/features/live/presentation/workout_summary_screen.dart';
import 'package:yakada/features/measurements/presentation/measurement_entry_screen.dart';
import 'package:yakada/features/measurements/presentation/measurement_metric_screen.dart';
import 'package:yakada/features/measurements/presentation/measurements_screen.dart';
import 'package:yakada/features/profile/presentation/profile_screen.dart';
import 'package:yakada/features/routines/presentation/routine_detail_screen.dart';
import 'package:yakada/features/routines/presentation/routine_editor_screen.dart';
import 'package:yakada/features/routines/presentation/workout_tab_screen.dart';
import 'package:yakada/features/settings/presentation/calculator_settings_screen.dart';
import 'package:yakada/features/settings/presentation/data_settings_screen.dart';
import 'package:yakada/features/settings/presentation/settings_screen.dart';
import 'package:yakada/features/stats/presentation/main_exercises_screen.dart';
import 'package:yakada/features/stats/presentation/monthly_report_screen.dart';
import 'package:yakada/features/stats/presentation/muscle_distribution_screen.dart';
import 'package:yakada/features/stats/presentation/muscle_sets_screen.dart';
import 'package:yakada/features/stats/presentation/stats_screen.dart';
import 'package:yakada/shared/launch/live_navigation.dart';

import '../helpers/fixtures.dart';
import '../helpers/pump_app.dart';

void main() {
  final routes = <String, bool Function(Widget)>{
    Routes.home: (w) => w is HomeScreen,
    Routes.workout: (w) => w is WorkoutTabScreen,
    Routes.profile: (w) => w is ProfileScreen,
    Routes.live: (w) => w is LiveWorkoutScreen,
    Routes.finishWorkout: (w) => w is FinishWorkoutScreen,
    Routes.workoutSummary('w1'):
        (w) => w is WorkoutSummaryScreen && w.workoutId == 'w1',
    Routes.workoutDetail('w1'):
        (w) => w is WorkoutDetailScreen && w.workoutId == 'w1',
    Routes.workoutEdit('w1'):
        (w) => w is WorkoutEditScreen && w.workoutId == 'w1',
    Routes.routineNew(): (w) => w is RoutineEditorScreen && w.routineId == null,
    Routes.routineNew(folderId: 'f', fromWorkout: 'w'):
        (w) =>
            w is RoutineEditorScreen &&
            w.folderId == 'f' &&
            w.fromWorkoutId == 'w',
    Routes.routine('r1'):
        (w) => w is RoutineDetailScreen && w.routineId == 'r1',
    Routes.routineEdit('r1'):
        (w) => w is RoutineEditorScreen && w.routineId == 'r1',
    Routes.exercisePicker(): (w) => w is ExercisePickerScreen && !w.single,
    Routes.exercisePicker(single: true):
        (w) => w is ExercisePickerScreen && w.single,
    Routes.exerciseNew(duplicateOf: 'e'):
        (w) => w is ExerciseFormScreen && w.duplicateOf == 'e',
    Routes.exercise(bench.id):
        (w) => w is ExerciseDetailScreen && w.exerciseId == bench.id,
    Routes.exerciseEdit('e'):
        (w) => w is ExerciseFormScreen && w.exerciseId == 'e',
    Routes.calendar: (w) => w is CalendarScreen,
    Routes.stats: (w) => w is StatsScreen,
    Routes.statsMuscles: (w) => w is MuscleSetsScreen,
    Routes.statsDistribution: (w) => w is MuscleDistributionScreen,
    Routes.statsExercises: (w) => w is MainExercisesScreen,
    Routes.statsReport(month: '2025-06'):
        (w) => w is MonthlyReportScreen && w.month == '2025-06',
    Routes.measurements: (w) => w is MeasurementsScreen,
    Routes.measurementEntry(day: 20000):
        (w) => w is MeasurementEntryScreen && w.day == 20000,
    Routes.measurementMetric(BodyMetric.waist):
        (w) => w is MeasurementMetricScreen && w.metric == BodyMetric.waist,
    '/measurements/metric/unknown': (w) => w is MeasurementsScreen,
    Routes.settings: (w) => w is SettingsScreen,
    Routes.settingsCalculators: (w) => w is CalculatorSettingsScreen,
    Routes.settingsData: (w) => w is DataSettingsScreen,
    '/unknown': (w) => w is HomeScreen,
  };

  routes.forEach((path, matches) {
    testWidgets('$path opens its screen', (tester) async {
      await pumpApp(tester, initialLocation: path);
      expect(find.byWidgetPredicate(matches), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('the app boots on Home and switches tabs', (tester) async {
    await pumpApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    final bar = find.byType(NavigationBar);
    expect(find.byType(NavigationDestination), findsNWidgets(3));
    await tester.tap(find.descendant(of: bar, matching: find.text('Profile')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  testWidgets('a cold start reopens the active workout above Home', (
    tester,
  ) async {
    await pumpApp(tester, prepare: (env) => env.active.startEmpty());
    expect(find.byType(LiveWorkoutScreen), findsOneWidget);
    GoRouter.of(tester.element(find.byType(LiveWorkoutScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('openLiveWorkout returns to an open live screen', (tester) async {
    await pumpApp(tester, prepare: (env) => env.active.startEmpty());
    final live = tester.element(find.byType(LiveWorkoutScreen));
    unawaited(GoRouter.of(live).push(Routes.exercise(bench.id)));
    await tester.pumpAndSettle();
    openLiveWorkout(tester.element(find.byType(ExerciseDetailScreen)));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseDetailScreen), findsNothing);
    expect(find.byType(LiveWorkoutScreen, skipOffstage: false), findsOneWidget);
  });

  test('query values are encoded', () {
    expect(
      Routes.routineNew(folderId: 'a b&c'),
      '/routines/new?folderId=a+b%26c',
    );
    expect(Routes.statsReport(), '/stats/report');
  });
}
