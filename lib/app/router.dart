import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/models/enums.dart';
import '../features/calendar/presentation/calendar_screen.dart';
import '../features/exercises/presentation/exercise_detail_screen.dart';
import '../features/exercises/presentation/exercise_form_screen.dart';
import '../features/exercises/presentation/exercise_picker_screen.dart';
import '../features/history/presentation/workout_detail_screen.dart';
import '../features/history/presentation/workout_edit_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/live/presentation/finish_workout_screen.dart';
import '../features/live/presentation/live_workout_screen.dart';
import '../features/live/presentation/workout_summary_screen.dart';
import '../features/measurements/presentation/measurement_entry_screen.dart';
import '../features/measurements/presentation/measurement_metric_screen.dart';
import '../features/measurements/presentation/measurements_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/routines/presentation/routine_detail_screen.dart';
import '../features/routines/presentation/routine_editor_screen.dart';
import '../features/routines/presentation/workout_tab_screen.dart';
import '../features/settings/presentation/calculator_settings_screen.dart';
import '../features/settings/presentation/data_settings_screen.dart';
import '../features/settings/presentation/hevy_import_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/stats/presentation/main_exercises_screen.dart';
import '../features/stats/presentation/monthly_report_screen.dart';
import '../features/stats/presentation/muscle_distribution_screen.dart';
import '../features/stats/presentation/muscle_sets_screen.dart';
import '../features/stats/presentation/stats_screen.dart';
import 'routes.dart';
import 'shell_scaffold.dart';
import 'tab_fade.dart';

GoRouter createRouter({String initialLocation = Routes.home}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  // Every route except the tab roots lives on the root navigator, so it covers
  // the tab bar and opens from anywhere.
  GoRoute page(
    String path,
    Widget Function(GoRouterState state) build, {
    GoRouterRedirect? redirect,
  }) => GoRoute(
    path: path,
    parentNavigatorKey: rootKey,
    redirect: redirect,
    builder: (_, state) => build(state),
  );
  StatefulShellBranch tab(String path, Widget screen) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => screen)],
  );
  String id(GoRouterState state) => state.pathParameters['id']!;
  String? query(GoRouterState state, String key) =>
      state.uri.queryParameters[key];

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    // Unknown paths can only come from outside the app.
    onException: (_, _, router) => router.go(Routes.home),
    routes: [
      StatefulShellRoute(
        parentNavigatorKey: rootKey,
        builder: (_, _, shell) => ShellScaffold(shell: shell),
        navigatorContainerBuilder:
            (_, shell, tabs) =>
                TabFade(currentIndex: shell.currentIndex, children: tabs),
        branches: [
          tab(Routes.home, const HomeScreen()),
          tab(Routes.workout, const WorkoutTabScreen()),
          tab(Routes.profile, const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: Routes.live,
        parentNavigatorKey: rootKey,
        pageBuilder:
            (_, state) => CustomTransitionPage(
              key: state.pageKey,
              // `openLiveWorkout` finds the page by this name.
              name: Routes.live,
              fullscreenDialog: true,
              child: const LiveWorkoutScreen(),
              transitionsBuilder:
                  (_, animation, _, child) => SlideTransition(
                    position: animation.drive(
                      Tween(
                        begin: const Offset(0, 1),
                        end: Offset.zero,
                      ).chain(CurveTween(curve: Curves.easeOutCubic)),
                    ),
                    child: child,
                  ),
            ),
      ),
      page(Routes.finishWorkout, (_) => const FinishWorkoutScreen()),
      page('/workouts/:id', (s) => WorkoutDetailScreen(workoutId: id(s))),
      page(
        '/workouts/:id/summary',
        (s) => WorkoutSummaryScreen(workoutId: id(s)),
      ),
      page('/workouts/:id/edit', (s) => WorkoutEditScreen(workoutId: id(s))),
      // Fixed paths come before the paths with an ID.
      page(
        '/routines/new',
        (s) => RoutineEditorScreen(
          folderId: query(s, 'folderId'),
          fromWorkoutId: query(s, 'fromWorkout'),
        ),
      ),
      page('/routines/:id', (s) => RoutineDetailScreen(routineId: id(s))),
      page('/routines/:id/edit', (s) => RoutineEditorScreen(routineId: id(s))),
      page(
        '/exercise-picker',
        (s) => ExercisePickerScreen(single: query(s, 'single') == '1'),
      ),
      page(
        '/exercise/new',
        (s) => ExerciseFormScreen(duplicateOf: query(s, 'duplicateOf')),
      ),
      page('/exercise/:id', (s) => ExerciseDetailScreen(exerciseId: id(s))),
      page('/exercise/:id/edit', (s) => ExerciseFormScreen(exerciseId: id(s))),
      page(Routes.calendar, (_) => const CalendarScreen()),
      page(Routes.stats, (_) => const StatsScreen()),
      page(Routes.statsMuscles, (_) => const MuscleSetsScreen()),
      page(Routes.statsDistribution, (_) => const MuscleDistributionScreen()),
      page(Routes.statsExercises, (_) => const MainExercisesScreen()),
      page(
        '/stats/report',
        (s) => MonthlyReportScreen(month: query(s, 'month')),
      ),
      page(Routes.measurements, (_) => const MeasurementsScreen()),
      page(
        '/measurements/entry',
        (s) => MeasurementEntryScreen(day: int.tryParse(query(s, 'day') ?? '')),
      ),
      page(
        '/measurements/metric/:metric',
        (s) => MeasurementMetricScreen(metric: _metric(s)!),
        redirect: (_, s) => _metric(s) == null ? Routes.measurements : null,
      ),
      page(Routes.settings, (_) => const SettingsScreen()),
      page(Routes.settingsCalculators, (_) => const CalculatorSettingsScreen()),
      page(Routes.settingsData, (_) => const DataSettingsScreen()),
      page(Routes.importHevy, (_) => const HevyImportScreen()),
    ],
  );
}

BodyMetric? _metric(GoRouterState state) =>
    BodyMetric.values.asNameMap()[state.pathParameters['metric']];
