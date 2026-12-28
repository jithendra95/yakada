import '../domain/models/enums.dart';

/// Path builders. Pass IDs only, never objects.
abstract final class Routes {
  static const home = '/home';
  static const workout = '/workout';
  static const profile = '/profile';

  /// Open it with `openLiveWorkout`, not with `push`.
  static const live = '/live';
  static const finishWorkout = '/live/finish';

  static String workoutSummary(String id) => '/workouts/$id/summary';
  static String workoutDetail(String id) => '/workouts/$id';

  /// Pops with true after a save.
  static String workoutEdit(String id) => '/workouts/$id/edit';

  /// Pops with the ID of the saved routine.
  static String routineNew({String? folderId, String? fromWorkout}) => _query(
    '/routines/new',
    {'folderId': folderId, 'fromWorkout': fromWorkout},
  );
  static String routine(String id) => '/routines/$id';
  static String routineEdit(String id) => '/routines/$id/edit';

  /// Use `pickExercises` instead of pushing this path.
  static String exercisePicker({bool single = false}) =>
      '/exercise-picker?single=${single ? 1 : 0}';

  /// Pops with the ID of the saved exercise.
  static String exerciseNew({String? duplicateOf}) =>
      _query('/exercise/new', {'duplicateOf': duplicateOf});
  static String exercise(String id) => '/exercise/$id';
  static String exerciseEdit(String id) => '/exercise/$id/edit';

  static const calendar = '/calendar';
  static const stats = '/stats';
  static const statsMuscles = '/stats/muscles';
  static const statsDistribution = '/stats/distribution';
  static const statsExercises = '/stats/exercises';

  /// [month] has the form `yyyy-MM`. Null shows the current month.
  static String statsReport({String? month}) =>
      _query('/stats/report', {'month': month});

  static const measurements = '/measurements';

  /// [day] is an epoch day. Null starts an entry for today.
  static String measurementEntry({int? day}) =>
      _query('/measurements/entry', {'day': day?.toString()});
  static String measurementMetric(BodyMetric metric) =>
      '/measurements/metric/${metric.name}';

  static const settings = '/settings';
  static const settingsCalculators = '/settings/calculators';
  static const settingsData = '/settings/data';
  static const importHevy = '/settings/data/hevy';

  static String _query(String path, Map<String, String?> values) {
    final query = {
      for (final MapEntry(:key, :value) in values.entries)
        if (value != null) key: value,
    };
    return query.isEmpty
        ? path
        : Uri(path: path, queryParameters: query).toString();
  }
}
