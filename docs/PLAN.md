# Yakada architecture

Section 11 lists details that you need before you change code. `docs/FEATURES.md` ("the spec") describes the behaviour.

## 1. Directory tree

```
assets/data/                  built-in exercises and starter routines
assets/sounds/                rest sounds, also in android/app/src/main/res/raw/
lib/main.dart                 opens the database, loads settings, runs the app
lib/app/                      bootstrap, router, routes, tab shell
lib/core/                     ids, clock, epoch day, haptics
lib/domain/                   models, logic, repository interfaces; pure Dart
lib/data/db/                  drift tables, database, generated code
lib/data/{seed,repositories,derived,insights,stats}/
lib/data/{backup,import}/     JSON backup, CSV export, CSV import
lib/data/providers.dart       every shared provider
lib/services/notifications/   rest alert and workout notification
lib/shared/                   theme, widgets, formatters, body map, demos, launch helpers
lib/features/<x>/             screens and controllers
test/helpers/                 memory database, fixtures, pumpApp, big history
integration_test/             core journey and performance
```

Commit generated code (`*.g.dart`).

## 2. Database

**Conventions**
- IDs are TEXT: `newId()` gives 128-bit random hex, and seed exercises use stable slugs (`ex_barbell_bench_press`).
- Instants are INTEGER UTC milliseconds. `day` is INTEGER local epoch day, so calendar, streak and grouping queries need no timezone work.
- Weights are REAL kg, **never rounded on save**. Circumferences are metres.
- Enums are stored by name. Use `@DataClassName('XRow')` to avoid clashes with domain names.
- `beforeOpen` runs `PRAGMA foreign_keys=ON`. Use WAL and `synchronous=NORMAL`. `driftDatabase()` should run off the UI isolate.

| Table | Columns (`?` = nullable) | FKs and delete behaviour |
|---|---|---|
| `exercises` | id PK, name, equipment, type, uses_body_weight, instructions (JSON list), image_path?, is_custom, is_archived, pinned_note?, rest_seconds? (null = default, 0 = off), created_at | |
| `exercise_muscles` | exercise_id, muscle, is_primary; PK(exercise_id, muscle) | CASCADE |
| `routine_folders` | id, name, position, is_expanded | |
| `routines` | id, folder_id?, name, notes?, position, created_at, updated_at | folder SET NULL |
| `routine_exercises` | id, routine_id, exercise_id, position, superset_group?, rest_seconds?, notes? | routine CASCADE; exercise RESTRICT |
| `routine_sets` | id, routine_exercise_id, position, type, weight_kg?, reps_min?, reps_max?, duration_s?, distance_m? | CASCADE |
| `workouts` | id, status (`active`/`completed`), title, notes?, routine_id?, started_at, day, clock_accumulated_s, clock_running_since?, duration_s, body_weight_kg?, working_volume_kg, warmup_volume_kg, working_sets, warmup_sets, record_count, photo_path? | routine SET NULL |
| `workout_exercises` | id, workout_id, exercise_id, position, superset_group?, rest_seconds?, notes? | workout CASCADE; exercise RESTRICT |
| `workout_sets` | id, workout_exercise_id, position, type, weight_kg?, reps?, duration_s?, distance_m?, rpe?, is_completed, completed_at?, target_weight_kg?, target_reps_min?, target_reps_max?, target_duration_s?, target_distance_m?, load_kg?, volume_kg?, e1rm_kg? | CASCADE |
| `rest_timers` | id PK CHECK(id=1), workout_id, workout_exercise_id, set_id?, ends_at, total_seconds | workout CASCADE |
| `personal_records` | id, exercise_id, workout_id, set_id? (null = session record), kind, value, previous_value?, is_baseline, achieved_at | all CASCADE |
| `measurements` | day PK, note?, photo_path?, updated_at | |
| `measurement_values` | day, metric, value; PK(day, metric) | CASCADE |
| `settings` | key PK, value (JSON) | |

**Indexes**
- `workouts(status, started_at DESC, id DESC)`, `workouts(day)`, `workouts(routine_id, started_at)`
- `CREATE UNIQUE INDEX one_active ON workouts(status) WHERE status='active'`
- `workout_exercises(workout_id, position)`, `workout_exercises(exercise_id, workout_id)`
- `workout_sets(workout_exercise_id, position)`
- `personal_records(exercise_id, kind, achieved_at)`, `(workout_id)`, `(set_id)`
- `routines(folder_id, position)`, `routine_exercises(routine_id, position)`, `routine_exercises(exercise_id)`, `routine_sets(routine_exercise_id, position)`, `exercise_muscles(muscle)`

**SQL view `completed_sets`**: joins the three workout tables where the workout is completed and the set is checked. Columns: set_id, workout_id, workout_exercise_id, exercise_id, routine_id, started_at, day, type, weight_kg, reps, duration_s, distance_m, rpe, load_kg, volume_kg, e1rm_kg. All statistics read this view, so active data cannot leak in.

**Active workout**: an ordinary `workouts` row with `status='active'`, plus its children and an optional `rest_timers` row. Finishing changes the status in one transaction. Discarding deletes the row.

**Do not `watch()` workout tables for completed data.** Each logger write would re-run every history and stats query. Completed-data methods return `Future`s, and their providers watch `historyRevisionProvider`. Repositories bump it only on finish, edit, delete, restore or derived-data rebuild.

**Derived data** (`lib/data/derived/derived_data_service.dart`)
- Holds set load, volume and e1RM, workout totals, and `personal_records`.
- `Future<void> recomputeWorkouts(Set<String> workoutIds)`, `recomputeExercises(Set<String> exerciseIds)`, `recomputeAll()`.
- Finish, edit and delete recompute the affected exercises, using the union of exercises before and after an edit.
- A body-weight change recomputes workouts from that day until the next body-weight entry.
- Toggling the warm-up setting calls `recomputeAll()`.

## 3. Domain

```dart
enum ExerciseType { weightReps, bodyweightReps, weightedBodyweight, assistedBodyweight,
  duration, durationWeight, distanceDuration, weightDistance }
enum SetType { normal, warmup, drop, failure }
enum Equipment { none, barbell, dumbbell, kettlebell, machine, cable, plate, band, suspension, other }
enum Muscle { chest, upperBack, lats, lowerBack, traps, neck, shoulders, biceps, triceps, forearms,
  abdominals, quadriceps, hamstrings, glutes, calves, abductors, adductors, cardio, fullBody, other }
enum RecordKind { heaviestWeight, bestE1rm, bestSetVolume, bestSessionVolume, mostReps,
  mostSessionReps, longestDuration, longestDistance }
enum WeightUnit { kg, lb }  enum DistanceUnit { km, mi }  enum LengthUnit { cm, inch }
enum PreviousMode { anyWorkout, sameRoutine }  enum StatsBucket { week, month, year }
enum SetField { weight, reps, duration, distance }
extension ExerciseTypeX on ExerciseType { List<SetField> get fields; List<RecordKind> get recordKinds; bool get allowsRpe; }
```

**Models**: immutable, with `copyWith` and value equality. Nullable `copyWith` parameters take `T? Function()?` so null can be set.
- `Exercise{id,name,equipment,type,usesBodyWeight,primaryMuscle,secondaryMuscles,instructions,imagePath,isCustom,isArchived,pinnedNote,restSeconds}`
- `SetValues{double? weightKg; int? reps; int? durationS; double? distanceM}`
- `SetTargets{double? weightKg; int? repsMin; int? repsMax; int? durationS; double? distanceM}`
- `WorkoutSet{id,position,type,values,targets,rpe,isCompleted,completedAt,loadKg,volumeKg,e1rmKg}`
- `WorkoutExercise{id,exercise,position,supersetGroup,restSeconds,notes,List<WorkoutSet> sets}`
- `SessionClock{int accumulatedS; DateTime? runningSince}`
- `Workout{id,title,notes,routineId,startedAt,day,clock,durationS,bodyWeightKg,totals,recordCount,isActive}`
- `WorkoutTotals{workingVolumeKg,warmupVolumeKg,workingSets,warmupSets}`
- `WorkoutDetail{Workout workout; List<WorkoutExercise> exercises; List<PersonalRecord> records}`
- `WorkoutSummary{Workout workout; List<({String name,int sets})> preview; int exerciseCount}`
- `RoutineFolder{id,name,position,isExpanded}`, `Routine{id,folderId,name,notes,position}`, `RoutineSet{id,position,type,targets}`
- `RoutineExercise{id,exercise,position,supersetGroup,restSeconds,notes,sets}`, `RoutineDetail{routine,exercises}`, `RoutineSummary{routine,exerciseNames,lastPerformed}`
- `PersonalRecord{exerciseId,workoutId,setId,kind,value,previousValue,isBaseline,achievedAt}`
- `RestTimerState{workoutId,workoutExerciseId,setId,endsAt,totalSeconds}`
- `MeasurementEntry{int day; Map<BodyMetric,double> values; String? note; String? photoPath}`; `BodyMetric` = body weight, body fat, and the spec's circumferences
- `AppSettings`: all options in spec 2.8, plus `CalculatorSettings`

**Pure functions** (`lib/domain/logic/`)
```dart
// units.dart
double weightToDisplay(double kg, WeightUnit u);      // lb = kg / 0.45359237
double weightFromDisplay(double v, WeightUnit u);     // no rounding
double distanceToDisplay(double m, DistanceUnit u);  double distanceFromDisplay(double v, DistanceUnit u);
double lengthToDisplay(double m, LengthUnit u);      double lengthFromDisplay(double v, LengthUnit u);
String formatDecimal(double v, {int maxDecimals = 2, String locale}); // rounds here only, trims zeros
double? parseDecimal(String s);                       // accepts ',' and '.'
String formatDuration(int seconds);  int? parseDurationDigits(String digits); // "130" -> 90 s
// volume.dart
double? effectiveLoadKg({required ExerciseType type, required bool usesBodyWeight, double? weightKg, double? bodyWeightKg});
double? setVolumeKg({required ExerciseType type, required bool usesBodyWeight, required SetValues values, double? bodyWeightKg});
WorkoutTotals computeTotals(List<WorkoutExercise> exercises, {double? bodyWeightKg});
bool countsInStats(SetType t, {required bool includeWarmups});
// one_rep_max.dart
double? epley1Rm(double? loadKg, int? reps);          // reps==1 -> load; reps<1 or >12 -> null
// records.dart
class ExerciseBests { final Map<RecordKind,double> values; bool get isEmpty; }
class RecordHit { String? setId; RecordKind kind; double value; double? previous; bool isBaseline; }
({List<RecordHit> hits, ExerciseBests after}) evaluateSession({required Exercise exercise,
  required List<WorkoutSet> sets, required ExerciseBests before, required bool includeWarmups, double? bodyWeightKg});
List<PersonalRecord> replayRecords(Exercise e, List<ExerciseSession> oldestFirst, {required bool includeWarmups});
const recordEpsilon = 1e-6;                           // must beat the old value by more than this
// plates.dart, in display units; compute in integer thousandths
class PlateResult { List<double> perSide; double achieved; double difference; }
PlateResult calculatePlates({required double target, required double bar, required List<double> plates});
// warmup.dart
class WarmupStep { double percent; int reps; }
List<({double weight, int reps})> buildWarmup({required double working, required List<WarmupStep> scheme,
  required double roundingStep, double minimum = 0});
// muscles.dart
Map<Muscle,double> muscleSetCounts(Iterable<({Exercise exercise, int sets})> items); // 1 primary, 0.5 secondary
// streaks.dart
int weekStart(int epochDay, {required int firstWeekday});
({int current, int longest}) weeklyStreak(Iterable<int> days, {required int today, required int firstWeekday});
// live_rules.dart
int elapsedSeconds(SessionClock c, DateTime now);
SessionClock pauseClock(SessionClock c, DateTime now);  SessionClock resumeClock(SessionClock c, DateTime now);
SessionClock setElapsed(SessionClock c, int seconds, DateTime now);
List<Placeholder> resolvePlaceholders(List<WorkoutSet> sets, List<SetValues?> previous, {List<WorkoutSet> lastSession}); // history > target; carries values over only without history
SetField? firstInvalidField(ExerciseType t, SetValues v);
WorkoutSet? matchPrevious(List<WorkoutSet> current, int index, List<WorkoutSet> previous); // nth of same type
bool shouldStartRest({required List<WorkoutExercise> all, required String exerciseId, required String setId});
String? nextSupersetExercise(List<WorkoutExercise> all, String exerciseId);
List<WorkoutExercise> normaliseSupersets(List<WorkoutExercise> all); // dissolves groups of one
int resolveRest({int? workoutExercise, int? exercise, required int fallback});
bool hasStructuralChange(RoutineDetail r, WorkoutDetail w);
String defaultTitle(DateTime localStart, {String? routineName});
```

**Calculation decisions**
- Full-bodyweight exercises set `usesBodyWeight`; custom ones never do.
- Missing body weight: assisted and plain bodyweight volume is null, and weighted bodyweight uses added weight only.
- `heaviestWeight` uses the entered weight; e1RM uses the effective load.
- Baseline hits are stored but show no highlight or medal and are not in `record_count`.
- When a set is added, copy the values of the set above into its `target_*` columns.

## 4. Repositories and providers

```dart
abstract interface class ExerciseRepository {
  Stream<List<Exercise>> watchAll({bool includeArchived = false});
  Future<Exercise?> getById(String id);
  Future<List<Exercise>> getByIds(List<String> ids);      // preserves order
  Future<List<String>> recentIds({int limit = 10});
  Future<String> createCustom(ExerciseDraft draft);
  Future<void> updateCustom(String id, ExerciseDraft draft); // throws StateError if type changes
  Future<String> duplicate(String id);
  Future<void> archive(String id);                        // throws StateError for built-ins
  Future<void> setPinnedNote(String id, String? note);
  Future<void> setRestSeconds(String id, int? seconds);
}
abstract interface class RoutineRepository {
  Stream<List<RoutineFolder>> watchFolders();
  Stream<List<RoutineSummary>> watchRoutines();
  Future<RoutineDetail?> getDetail(String id);
  Future<String> save(RoutineDetail detail);              // upsert, replaces children in one transaction
  Future<String> duplicate(String id);
  Future<void> delete(String id);
  Future<void> moveRoutine(String id, {String? folderId, required int position});
  Future<String> createFolder(String name);
  Future<void> renameFolder(String id, String name);
  Future<void> setFolderExpanded(String id, bool expanded);
  Future<void> reorderFolders(List<String> ids);
  Future<void> deleteFolder(String id);
  Future<RoutineDetail> draftFromWorkout(String workoutId); // unsaved
  Future<void> updateFromWorkout(String routineId, String workoutId);
  Future<List<RoutineDetail>> starterTemplates();
}
abstract interface class ActiveWorkoutRepository {
  Stream<String?> watchActiveId();                        // distinct
  Future<WorkoutDetail?> load();
  Future<String> startEmpty();                            // starts throw ActiveWorkoutExists
  Future<String> startFromRoutine(String routineId);
  Future<String> startFromWorkout(String workoutId);
  Future<void> saveHeader(Workout w);
  Future<void> upsertExercises(List<WorkoutExercise> items); // rows only, not sets
  Future<void> upsertSets(Map<String, List<WorkoutSet>> byWorkoutExerciseId);
  Future<void> deleteExercises(List<String> ids);
  Future<void> deleteSets(List<String> ids);
  Future<Map<String, List<WorkoutSet>>> previousSets(List<String> exerciseIds, {String? routineId}); // by exerciseId
  Future<Map<String, ExerciseBests>> bests(List<String> exerciseIds);
  Future<RestTimerState?> loadRestTimer();
  Future<void> saveRestTimer(RestTimerState? state);      // null clears
  Future<String> finish(FinishInput input);
  Future<void> discard();
}
// FinishInput{String title; String? notes; DateTime startedAt; int durationS; String? photoPath}; drops unchecked sets
abstract interface class WorkoutRepository {              // completed only
  Future<List<WorkoutSummary>> page({({DateTime startedAt, String id})? before, int limit = 30});
  Future<WorkoutDetail?> getDetail(String id);
  Future<void> saveEdited(WorkoutDetail detail);
  Future<void> delete(String id);
  Future<int> count();
  Future<Set<int>> trainedDays({int? fromDay, int? toDay});
  Future<List<WorkoutSummary>> onDay(int day);
}
abstract interface class ExerciseInsightsRepository {
  Future<List<ExerciseSession>> history(String exerciseId, {DateTime? before, int limit = 20});
  Future<List<ChartPoint>> series(String exerciseId, ExerciseMetric metric, {int? fromDay});
  Future<List<PersonalRecord>> currentRecords(String exerciseId);
  Future<List<({int reps, double weightKg, DateTime date, String workoutId})>> bestWeightByReps(String exerciseId);
  Future<List<ChartPoint>> routineVolume(String routineId, {int limit = 20});
}
abstract interface class StatsRepository {                // day ranges are inclusive
  Future<PeriodTotals> totals({int? fromDay, int? toDay});
  Future<List<({int bucketStart, PeriodTotals totals})>> series(StatsBucket b, {int? fromDay, int? toDay});
  Future<Map<Muscle, double>> setsPerMuscle({int? fromDay, int? toDay});
  Future<List<({int bucketStart, Map<Muscle, double> sets})>> muscleSeries(StatsBucket b, {int? fromDay});
  Future<List<({Exercise exercise, int workouts, int sets})>> topExercises({int? fromDay, int limit = 20});
}
abstract interface class MeasurementRepository {
  Stream<List<MeasurementEntry>> watchAll();              // newest first
  Future<MeasurementEntry?> getDay(int day);
  Future<void> save(MeasurementEntry entry);              // upsert by day
  Future<void> delete(int day);
  Future<double?> bodyWeightOn(int day);                  // latest on or before
}
abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}
abstract interface class BackupService {
  Future<String> exportJson();
  Future<void> restoreJson(String json);                  // validates fully, then replaces in one transaction
  Future<String> workoutsCsv();  Future<String> measurementsCsv();
  Future<void> deleteAllData();                           // then reseeds
}
abstract interface class NotificationService {
  Future<void> init();
  Future<bool> requestPermission();
  Future<void> scheduleRestEnd({required DateTime endsAt, required String exerciseName,
    required RestSound sound, required SoundLevel level, required bool vibrate});
  Future<void> cancelRest();
}
```
Supporting types, in `domain/models`:
- `ExerciseDraft`: the `Exercise` fields a user can edit
- `ExerciseSession{workoutId,title,startedAt,bodyWeightKg,sets}`, `ChartPoint{DateTime date; double value; String? workoutId}`
- `PeriodTotals{workouts,durationS,volumeKg,sets,reps,records}`, `ExerciseMetric`, `RestSound`, `SoundLevel{off,low,normal,high}`

**Shared providers** (`lib/data/providers.dart`)
- Infrastructure: `databaseProvider`, `clockProvider` (`DateTime Function()`), `historyRevisionProvider` (`StateProvider<int>`)
- Repositories and services: `exerciseRepositoryProvider`, `routineRepositoryProvider`, `activeWorkoutRepositoryProvider`, `workoutRepositoryProvider`, `exerciseInsightsRepositoryProvider`, `statsRepositoryProvider`, `measurementRepositoryProvider`, `settingsRepositoryProvider`, `backupServiceProvider`, `notificationServiceProvider`
- `settingsProvider`: `NotifierProvider<SettingsNotifier, AppSettings>` with `Future<void> update(AppSettings Function(AppSettings) change)`. It is synchronous because `main` loads the initial value and overrides it.
- `exercisesProvider` (`StreamProvider<List<Exercise>>`), `exerciseByIdProvider` (`Provider.family<Exercise?, String>`), `foldersProvider`, `routinesProvider`, `activeWorkoutIdProvider` (`StreamProvider<String?>`), `measurementsProvider`
- `workoutDetailProvider` (`FutureProvider.autoDispose.family<WorkoutDetail?, String>`, watches the revision)

## 5. Routes

Three `StatefulShellRoute` branches, stacked by `TabFade`, hold only the tab roots. Every other route is top level on the root navigator, so it opens from any tab or from the live workout. Pass IDs only, never `extra`.

| Path | Screen | Pop result |
|---|---|---|
| `/home` | `HomeScreen` | |
| `/workout` | `WorkoutTabScreen` | |
| `/profile` | `ProfileScreen` | |
| `/live` | `LiveWorkoutScreen`, slide-up page | |
| `/live/finish` | `FinishWorkoutScreen` | |
| `/workouts/:id/summary` | `WorkoutSummaryScreen` | |
| `/workouts/:id` | `WorkoutDetailScreen` | |
| `/workouts/:id/edit` | `WorkoutEditScreen` | `bool` |
| `/routines/new?folderId=&fromWorkout=` | `RoutineEditorScreen` | `String?` routine ID |
| `/routines/:id`, `/routines/:id/edit` | `RoutineDetailScreen`, `RoutineEditorScreen` | |
| `/exercise-picker?single=0\|1` | `ExercisePickerScreen` | `List<String>?` |
| `/exercise/new?duplicateOf=`, `/exercise/:id/edit` | `ExerciseFormScreen` | `String?` exercise ID |
| `/exercise/:id` | `ExerciseDetailScreen` | |
| `/calendar` | `CalendarScreen` | |
| `/stats`, `/stats/muscles`, `/stats/distribution`, `/stats/exercises`, `/stats/report?month=yyyy-MM` | `lib/features/stats/presentation` | |
| `/measurements`, `/measurements/entry?day=`, `/measurements/metric/:metric` | `lib/features/measurements/presentation` | |
| `/settings`, `/settings/calculators`, `/settings/data`, `/settings/data/hevy` | `lib/features/settings/presentation` | |

`lib/app/routes.dart` holds path builders (`Routes.exercise(id)`). Declare `/routines/new` and `/exercise/new` before their `:id` routes.

**Cross-feature entry points**
- `Future<List<String>?> pickExercises(BuildContext c, {bool single = false})`
- `WorkoutLauncher.startEmpty(c, ref)`, `.startRoutine(c, ref, routineId)`, `.repeatWorkout(c, ref, workoutId)`, in `lib/shared/launch/`. If a workout is active, they offer Resume, Discard and start, or Cancel, and then push `/live`.

**Cross-feature widgets**
- `MinimisedWorkoutBar`, in `lib/features/live/presentation/minimised_workout_bar.dart`, mounted by the shell above the tab bar. It floats, so the shell sets `extendBody`. The scaffold then puts the height of the card and the tab bar into the bottom padding of `MediaQuery`. A scroll view on a tab must add `MediaQuery.paddingOf(context).bottom` to its own padding.
- `BodyMap`
- `WeeklyActivityChart`, in `lib/features/stats/widgets/`, used by the profile

After a cold start with an active workout, the app opens home and then pushes `/live`.

## 6. Live logger state

**State shape**, normalised so rows can select narrowly:
```dart
class LiveState { Workout workout; List<String> exerciseOrder; Map<String,LiveExercise> exercises;
  Map<String,WorkoutSet> sets; Map<String,List<WorkoutSet>> previous; Map<String,Set<RecordKind>> medals; }
// LiveExercise = WorkoutExercise without sets, plus List<String> setIds
final liveWorkoutProvider = AsyncNotifierProvider<LiveWorkoutController, LiveState?>(...);
final liveSetProvider / liveExerciseProvider = Provider.autoDispose.family<..., String>(select from liveWorkoutProvider);
final restTimerProvider = NotifierProvider<RestTimerController, RestTimerState?>(...);
```

**Controller methods**
- Sets: `setValue(setId, SetField, num?)`, `setType`, `setRpe`, `toggleComplete(setId)` returning `ToggleResult` (`completed`, `reopened`, or `invalid(field)`), `copyPrevious`, `addSet`, `removeSet`, `undoRemoveSet`, `insertWarmups`
- Exercises: `addExercises(ids)`, `replaceExercise`, `removeExercise`, `reorder`, `groupSuperset`, `leaveSuperset`, `setNote`, `setRest`
- Session: `pause`, `resume`, `setElapsed`, `setStart`, `flush`, `finish`, `discard`

**Rebuild granularity**
- `LiveWorkoutScreen` watches only `exerciseOrder`. The list is a `CustomScrollView` with `SliverList.builder`, keyed by ID.
- A card watches its header fields and `setIds`. A row watches a record of `(type, isCompleted, rpe, medals, placeholders)`, **not the typed values**.
- Each input owns its `TextEditingController` and `FocusNode`. A keystroke updates the controller state but rebuilds only that `TextField`. The field takes external values (copy previous, accept placeholder) only when they differ from its parsed text.
- The summary row selects volume and set count over completed sets only.
- Clocks are leaf widgets that own a one-second timer aligned to the wall clock, inside a `RepaintBoundary`. They take `endsAt` or `SessionClock` as input. No provider ticks.

**Persistence**
- Memory is the source of truth while logging. A serial write queue holds dirty set, exercise and header IDs.
- Typing is debounced by 250 ms and coalesced per row. Check, uncheck, structural changes and rest changes write immediately.
- Flush on focus loss, on `inactive`/`paused` lifecycle states, and before finish. A process kill can therefore lose at most about 250 ms of typing.
- Failed writes keep their dirty IDs, retry once, then show an error.

**Rest timer**
- `endsAt` is the only truth. Start and ±15 s save the row and then reschedule the notification. Skip and uncheck cancel both. A change of sound, volume, or vibration reschedules the alert of a running rest.
- On resume or cold start, reload the row. If `endsAt` has passed, clear it without an alert.
- Android workout notification: Dart sends finished texts to `LiveNotification.kt`, which stores them. The system draws the time. An exact alarm, with the notification timeout as a backup, turns the countdown into "Rest is over" without Dart. No foreground service is needed.
- Notification buttons reach one isolate through `LiveNotificationActions.kt`: the open app, or a short-lived engine that runs `workoutActionsMain`. Both use the live controllers. `bootstrap` calls `attach` before it opens the database, so the two never write at the same time.
- The scheduled alert is the only sound source, in foreground and background, so alerts never double. On Android, `RestAlert.kt` plays it with alarm usage, because a notification sound is silent when the ringer is off. iOS uses the plugin. `tool/generate_sounds.py` sets the loudness of each level by RMS. In the foreground, also show an in-app banner and a haptic.

**Records**: load `bests` when an exercise enters the workout. Run `evaluateSession` for that exercise only, on check, uncheck, or an edit to a checked set. Only `SetRow` starts the highlight, from the hits that `toggleComplete` returns, so a restore or a scroll never replays it. `RecordPulsePainter` repaints the row without a rebuild. The setting keeps its stored key, `liveRecordBanner`.

## 7. Shared widgets and theme

**Theme**: `AppTheme.light()` and `AppTheme.dark()` on Material 3, with an `AppTokens` `ThemeExtension`.

The palette holds red, black, white, and neutral greys, plus gold for records only.

| Token | Dark | Light | Use |
|---|---|---|---|
| background | `#0C0C0C` | `#F3F3F3` | Bands between panels |
| bar | `#0C0C0C` | `#FFFFFF` | App bar, tab bar, filters |
| surface / raised | `#171717` / `#262626` | `#FFFFFF` / `#EFEFEF` | Panels / inputs, quiet buttons, tracks |
| outline | `#333333` | `#E0E0E0` | Hairlines |
| text / textMuted | `#F5F5F5` / `#A6A6A6` | `#171717` / `#5E5E5E` | |
| accent / onAccent | `#E4000B` / `#FFFFFF` | `#E4000B` / `#FFFFFF` | Red fills, lines, large icons |
| accentText | `#FF5A5F` | `#C8000A` | Red text and small icons |
| ink / onInk | `#F5F5F5` / `#141414` | `#1C1C1C` / `#FFFFFF` | Selected controls, second strong button |
| hero | `#1F1F1F` | `#1C1C1C` | `InkBlock`, dark in both modes |
| setComplete | `#2A1517` | `#FDF0F0` | Row tint of a checked set |
| record / onRecord | `#F5C043` / `#171717` | `#AD7A00` / `#FFFFFF` | Record medals and fills, never text |
| recordTint | `#453508` | `#FFE9B0` | Row tint at the peak of a record pulse |

| Text style | Size / weight | Use |
|---|---|---|
| displayLarge, Medium, Small | 40, 36, 32 / 600 | One large figure in a sheet |
| headlineLarge, Medium, Small | 28, 24, 20 / 600 | Rest countdown, tab titles, page headings |
| titleLarge, Medium, Small | 18, 16, 14 / 600 | App bar and sheets, sections and exercises, small figures |
| bodyLarge, Medium, Small | 15, 14, 13 / 400 | Rows, text, captions |
| labelLarge, Medium, Small | 14, 12, 11 / 500 | Buttons, stat labels, column headers |

- Red marks the main action, live state, selection, and progress. Give each screen one dominant red element.
- Gold marks records and nothing else. It never pulses more than three times per second.
- Red never marks an error. Errors and destructive actions use an icon, words, and an `ink` outline.
- `rpeColor` runs from grey to red. `supersetColor` repeats three colours, so always show the group label.
- `Panel` runs from edge to edge with 8 px bands between blocks. `AppCard` has round corners. Use it only for an object that the user picks, such as a routine.
- All text uses Inter with tabular figures. Three weights carry the hierarchy: 400 for body, 500 for labels and list titles, 600 for titles and figures. `Inter-Bold` serves only the bold text setting of the phone.
- Take sizes and weights from the text theme. `TextStyle.strong` (600) marks a value or a state. Only the previous-value cell sets a `fontSize`, to fit its column.
- Spacing 4/8/12/16/24. Screen gutters are 16. Radius 8 for marks, 12 for buttons, inputs and cards, 16 for sheets.
- The main button is 48 high. Other buttons are 40 high inside a 48 touch target. Rows are at least 48 high. `context.motion(ms)` returns zero if the user reduces motion.
- The rest countdown shows in the dock. The header repeats it only while the keyboard hides the dock.
- `test/shared/format_theme_test.dart` checks a contrast of 4.5 for every text pair and 3 for record medals.
- `tool/screens_test.dart` renders every main screen to PNG files. Run `OUT=/tmp/shots ONLY=home,live THEME=dark SCALE=2 flutter test tool/screens_test.dart`. Every variable is optional.
- `tool/subset_fonts.py` cuts the four Inter files from the official variable font. Flutter 3.29 does not map `fontWeight` to a variable font.
- `tool/generate_icons.py` draws the launcher icons in the same red, black, and white.

**Motion** (`lib/shared/theme/motion.dart`)

| What moves | How |
|---|---|
| New set, warm-up, or exercise in the logger | `Reveal` grows it in. `ItemMotion` finds what is new |
| Removed set or exercise | `ClosingGap` closes the space. A swiped row closes itself first |
| Rest dock | Slides in and out. The keyboard bar replaces it at once |
| Routine folder | Its routines grow in. The header closes the gap |
| Volume in the logger header | Counts to the new total |
| Line and bar charts | Rise once. They rise again if the number of points changes, otherwise each point moves |
| Meter bars and the radar | Move to new values, but not on first show |
| `HeldAsync` | Fades the first data in after a wait |
| Tabs | The chosen tab fades in. `TabFade` keeps every tab alive |
| Pages | Zoom on Android, slide and swipe back on iOS. The Android back gesture preview also needs `enableOnBackInvokedCallback` in the manifest |

- Use `context.motion(Motion.x)` for each duration. It gives zero with reduced motion.
- Animate a change that the user makes. Never animate a restored list or an item that scrolls into view.
- Keep the widget tree in the same shape during and after an animation, or a row loses its text and focus.
- Animate one card or row, never the whole list. Fade a list only for a moment.

**Widgets**
- Set editing: `SetGrid` (column widths by `ExerciseType`), `MetricInputField({required SetField field, required num? canonicalValue, required num? placeholder, required ValueChanged<num?> onChanged, FocusNode? focusNode})` (unit-aware, canonical in and out), `SetTypeBadge`, `SupersetFrame`, `DeleteBackground`, `showSetTypeSheet`, `showRpeSheet`, `showDurationPicker`
- General: `Panel`, `InkBlock`, `AppCard`, `TabAppBar`, `FilterBar`, `SheetHeader`, `SheetTitle`, `SectionHeader`, `ListLabel`, `StatTile`, `EmptyState`, `ErrorRetry`, `ExerciseThumbnail`, `ExerciseTile`, `ExerciseSetsLine`, `ExerciseHero`, `MuscleChip`, `Reveal`, `ClosingGap`, `FilterChipRow`, `PrimaryButton` (`red`, `ink`, `quiet`), `confirmDialog`, `showActionSheet`, `RecordMedal`, `SimpleLineChart(points, formatter, onTap)`, `SimpleBarChart`
- `BodyMap({required Map<Muscle,double> intensity, bool compact = false})`, intensity 0..1, front and back, original `CustomPainter` paths
- `Formatters` from `formattersProvider` (units and locale): `weight`, `volume`, `distance`, `length`, `duration`, `date`, `setLine`

## 8. Seed data

- `exercises.json` holds the built-in exercises, and `starter_routines.json` holds the starter templates.
- Entry format: `{"id","name","equipment","type","bw","primary","secondary":[],"steps":[]}`, under a root `{"version":1,"exercises":[...]}`.
- Each exercise gets 3 to 5 short steps written from scratch: setup, movement, one cue. No copied text or media. Round thumbnails show the demo, the user's photo, or an equipment icon.
- Seed in one batch transaction on create. When the asset version exceeds the stored `seed_version`, upsert built-ins but keep `pinned_note` and `rest_seconds`.

## 9. Tests

| Layer | Tests |
|---|---|
| Domain unit (most tests) | Units: 0.5 to 1000 lb in 0.5 steps round-trip in display; comma parsing. Volume for all 8 types with and without body weight. Epley at 0, 1, 12, 13 reps. Records: baseline, tie, in-session beat, warm-up toggle, session records, replay after delete. Plates: unreachable target, below bar, lb decimals. Warm-up rounding and bar floor. Streaks across year ends and both first weekdays. Clock pause and edit. Placeholders, previous matching, superset rest and next, structural diff |
| Repository, in-memory drift | Constraints and cascades, one-active index, start/reload/finish/discard, previous in both modes, edit and delete recompute records, body-weight propagation, archive, seed upgrade. Insights. Stats exclude active and unchecked sets, bucket edges, paging without gaps on equal timestamps. Backup round trip, bad JSON leaves data untouched, CSV escaping |
| Controller unit | Fake clock and fake notifications: debounce coalescing, flush, restore, ±15 s, expiry while suspended, medal re-evaluation |
| Widget | Set-row check with placeholders, invalid set, **a keystroke builds no other row** (build counter), picker multi-select, routine unsaved warning, history card, settings unit change |
| Integration (2) | (1) Start, log, minimise, finish, see in history. (2) Start, log, rebuild the app on the same DB file, resume with the rest timer intact |

Performance check: seed 1,500 workouts (about 30,000 sets) and assert with `EXPLAIN QUERY PLAN` that history paging and previous-set lookups use their indexes. Measure frame times in profile mode on a device; widget tests cannot prove 120 fps.

## 10. Constraints and risks

- **Live writes can wake history queries.** Do not `watch()` workout tables outside `watchActiveId`. Use the revision counter.
- **Derived data can go stale.** Send every completed-data write through `DerivedDataService`. `recomputeAll()` repairs it.
- **Some Android vendors delay alarms.** Google Play also restricts `USE_EXACT_ALARM` to certain app types. Check this before a store release.
- **Code shrinking can break notifications.** Test a scheduled notification in the release APK.
- **iOS is unproven.** Nobody has built it with Xcode yet.
- Schedule with `tz.TZDateTime.from(endsAt, tz.UTC)`, so no local timezone lookup is needed.
- The JSON backup covers every table plus `schemaVersion`, but no photo files. Restore and delete-all stay blocked while a workout is active.
- Ask for notification permission when the first rest timer starts, not at launch.

## 11. Implementation notes

Read this section before you code. It overrides the sections above where they differ.

**Imports and entry points**
- `lib/domain/domain.dart` exports all models, rules and repository interfaces. `lib/shared/shared.dart` exports all shared widgets, tokens, labels, formatters and launch helpers.
- `lib/app/bootstrap.dart` has `bootstrap({database, overrides})`. `main` and the integration tests use it.
- Screens live in `lib/features/<x>/presentation/<class_name>.dart`.
- `lib/data/repositories/mappers.dart` converts rows to models: `exerciseFromRow`, `loadExercises`, `workoutSetFromRow`, `workoutFromRow`, `recordFromRow`. Use it in new queries.

**Domain rules**
- `evaluateSession` returns at most one hit per record kind and session: the first set that reaches the session's best. A better later set takes over the medal.
- `SetTargets.asValues` uses the lower end of a rep range as the placeholder.
- `resolvePlaceholders` lets values flow between sets only if the last session has no set of that kind. `RoutineDraft` follows the same idea per exercise: `done` holds the library IDs with history.
- A weight of 0 is valid. A missing weight blocks completion.
- `shouldStartRest` and `nextSupersetExercise` take `WorkoutExercise.id`, not the library exercise ID.
- `WarmupStep.percent` runs from 0 to 100. `formatDecimal` also takes `grouping`.
- `SetValues` has `[field]` and `withField(field, value)`. `WorkoutTotals` has `volumeKg(includeWarmups:)` and `sets(includeWarmups:)`. Use them with `settings.includeWarmups`.
- `ExerciseTypeX.metrics` lists the chart metrics of a type.

**Repositories**
- `RoutineRepository.save` and `WorkoutRepository.saveEdited` set positions from list order and dissolve supersets of one.
- `saveEdited` keeps `isCompleted` as given. Mark sets that the user adds in the editor as completed, or statistics skip them.
- `starterTemplates` returns new IDs on every call, so `save` always inserts.
- `startFromWorkout` does not link the new workout to the original routine.
- `updateFromWorkout` keeps rep ranges and routine notes of exercises that remain.
- After "Discard and start new", the active ID changes. The live controller must watch `activeWorkoutIdProvider` and drop its pending writes.
- `BackupService` must call `onDataReplaced` after a restore or a full delete. It reloads the settings and bumps the history revision. Also call `db.notifyUpdates` if you bypass drift's typed writes.

**Import** (`lib/data/import`)
- `hevy_parser.dart` turns CSV text into an `ImportFile`. `hevy_exercises.dart` matches titles. Both run without Flutter and the database. `DriftImportService` writes the result.
- A workout ID is `hevy_<start minute>_<hash of the title>`, and a custom exercise ID is `hevy_ex_<hash of the title>_<type>`. Duplicate detection needs them, so never change `stableHash`, `exerciseKey`, or the ID format.
- Add a title to `hevyAliases` only if both names mean the same movement with the same equipment.

**UI**
- Open the live logger with `openLiveWorkout(context)`, never with `push`. It returns to an open logger instead of stacking a second one.
- `SetGrid` lays out one row, and `SetGridHeader` holds the column titles. Both use the same widths.
- Weight & distance exercises show metres or yards. Pass `shortDistance: true` to `MetricInputField` and `short: true` to `Formatters.distance`.
- `showSetTypeSheet` returns `({SetType? type, bool delete})?`, and `showRpeSheet` returns `({double? rpe})?`. A null record means the sheet closed without a choice.
- Dates and text are English only. Do not pass a locale to `DateFormat`; it fails without `initializeDateFormatting`.
- `restSoundName(sound, level)` gives the file name for `assets/sounds` and `res/raw`. The Android status bar icon is `@drawable/ic_notification`.

**Tests**
- `createEnv()` in `test/helpers/test_env.dart` gives the real providers on a memory database, with a movable clock and fake notifications. `env.logWorkout(...)` adds history.
- `pumpApp` boots the whole app. `pumpWidgetWithEnv` pumps one widget. Both take `prepare` to add data first.
- `insertBigHistory(db)` adds 1,500 workouts.
- Two `flutter test` processes can collide in `build/unit_test_assets` right after an asset or package change. Run one test directory alone first, then run the others in parallel.

**Packages**: `fl_chart` stays below 1.1.0, because 1.1.0 does not compile with Flutter 3.29. `sqlite3` is now a direct dependency for the database setup callback.
