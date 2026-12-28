import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/app.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';

import '../test/helpers/fixtures.dart';
import '../test/helpers/test_env.dart';

/// Draws the main screens at phone size, to check them by eye:
///
///     OUT=/tmp/shots flutter test tool/screens_test.dart
///
/// `ONLY=home,live` limits the scenes. `THEME=dark` draws one theme.
/// `SCALE=2` enlarges the text. `sheet_*.png` shows four screens side by side.
const _size = Size(412, 915);
const _ratio = 2.0;

final _env = Platform.environment;

typedef _Act = Future<void> Function(WidgetTester tester, TestEnv env);

class _Scene {
  const _Scene(
    this.name,
    this.path, {
    this.live = false,
    this.empty = false,
    this.act,
  });

  final String name;
  final String path;

  /// Starts a half-logged workout with a running rest.
  final bool live;

  /// Uses a database without any history.
  final bool empty;
  final _Act? act;
}

_Act _tap(Finder finder) => (tester, _) async {
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(finder.first);
};

_Act _then(List<_Act> acts) => (tester, env) async {
  for (final act in acts) {
    await act(tester, env);
    await _settle(tester);
  }
};

_Act _scroll(double by, {Finder? on}) => (tester, _) async {
  await tester.drag(
    on ?? find.byType(Scrollable).hitTestable().first,
    Offset(0, -by),
  );
};

final _scenes = [
  const _Scene('home', Routes.home),
  _Scene('home_scrolled', Routes.home, act: _scroll(500)),
  const _Scene('home_first_run', Routes.home, empty: true),
  const _Scene('home_with_live', Routes.workout, live: true),
  const _Scene('workout_tab', Routes.workout),
  _Scene(
    'workout_tab_menu',
    Routes.workout,
    act: _tap(find.byIcon(Icons.more_horiz)),
  ),
  const _Scene('live', Routes.live, live: true),
  _Scene('live_end', Routes.live, live: true, act: _scroll(1500)),
  _Scene(
    'live_keyboard',
    Routes.live,
    live: true,
    act: (tester, _) async {
      // A cover above the field takes the first tap.
      await tester.tapAt(tester.getCenter(find.byType(TextField).at(6)));
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * _ratio);
    },
  ),
  _Scene(
    'live_menu',
    Routes.live,
    live: true,
    act: _tap(find.byTooltip('Exercise options')),
  ),
  _Scene(
    'live_warmup',
    Routes.live,
    live: true,
    act: _then([
      _tap(find.byTooltip('Exercise options')),
      _tap(find.text('Add warm-up sets')),
    ]),
  ),
  _Scene('live_set_type', Routes.live, live: true, act: _tap(find.text('2'))),
  _Scene(
    'live_rpe',
    Routes.live,
    live: true,
    act: _then([
      (_, env) async => env.container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(rpeEnabled: true)),
      _tap(find.text('RPE').at(1)),
    ]),
  ),
  _Scene(
    'live_rest_picker',
    Routes.live,
    live: true,
    act: _tap(find.textContaining('Rest 2')),
  ),
  _Scene(
    'live_time',
    Routes.live,
    live: true,
    act: _tap(find.text('Duration')),
  ),
  _Scene(
    'live_settings',
    Routes.live,
    live: true,
    act: _then([_scroll(1500), _tap(find.text('Workout settings'))]),
  ),
  _Scene(
    'live_discard',
    Routes.live,
    live: true,
    act: _then([_scroll(1500), _tap(find.text('Discard workout'))]),
  ),
  const _Scene('finish', Routes.finishWorkout, live: true),
  _Scene('summary', Routes.workoutSummary(_newestId)),
  _Scene('exercise', Routes.exercise(_benchId)),
  _Scene('exercise_scrolled', Routes.exercise(_benchId), act: _scroll(600)),
  _Scene(
    'exercise_history',
    Routes.exercise(_benchId),
    act: _tap(find.text('History')),
  ),
  _Scene(
    'exercise_how_to',
    Routes.exercise(_benchId),
    act: _tap(find.text('How to')),
  ),
  _Scene('exercise_new', Routes.exerciseNew()),
  _Scene(
    'picker',
    Routes.exercisePicker(),
    act: _then([
      _tap(find.byType(ListTile).at(1)),
      _tap(find.byType(ListTile).at(3)),
    ]),
  ),
  _Scene('history_detail', Routes.workoutDetail(_newestId)),
  _Scene('history_edit', Routes.workoutEdit(_newestId)),
  _Scene('routine', Routes.routine(_routineId)),
  _Scene('routine_edit', Routes.routineEdit(_routineId)),
  const _Scene('profile', Routes.profile),
  const _Scene('stats', Routes.stats),
  const _Scene('stats_muscles', Routes.statsMuscles),
  const _Scene('stats_distribution', Routes.statsDistribution),
  const _Scene('stats_exercises', Routes.statsExercises),
  _Scene('stats_report', Routes.statsReport(month: '2025-05')),
  const _Scene('calendar', Routes.calendar),
  _Scene('calendar_year', Routes.calendar, act: _tap(find.text('Year'))),
  const _Scene('measurements', Routes.measurements),
  _Scene('measurement_entry', Routes.measurementEntry()),
  _Scene('measurement_metric', Routes.measurementMetric(BodyMetric.bodyWeight)),
  const _Scene('settings', Routes.settings),
  _Scene('settings_scrolled', Routes.settings, act: _scroll(900)),
  const _Scene('settings_calculators', Routes.settingsCalculators),
  const _Scene('settings_data', Routes.settingsData),
];

final _now = DateTime(2025, 6, 4, 18, 45);

const _benchId = 'ex_barbell_bench_press';

// Known after `setUpAll`, so the paths above use fixed IDs.
const _newestId = 'shot_newest';
const _routineId = 'shot_routine';

Override get _realAssets => assetLoaderProvider.overrideWithValue(
  (asset) async => File(asset).readAsStringSync(),
);

DatabaseConnection _open(File file) =>
    DatabaseConnection(NativeDatabase(file), closeStreamsSynchronously: true);

Future<Map<String, Exercise>> _library(TestEnv env) async => {
  for (final e in await env.exercises.watchAll().first) e.id: e,
};

const _days = {
  'Push': [
    (_benchId, 72.5, 8),
    ('ex_dumbbell_incline_bench_press', 26.0, 10),
    ('ex_barbell_overhead_press', 45.0, 8),
    ('ex_cable_triceps_pushdown', 27.5, 12),
  ],
  'Pull': [
    ('ex_barbell_deadlift', 120.0, 5),
    ('ex_cable_lat_pulldown', 60.0, 10),
    ('ex_cable_seated_row', 57.5, 10),
    ('ex_dumbbell_hammer_curl', 14.0, 12),
  ],
  'Legs': [
    ('ex_barbell_back_squat', 95.0, 6),
    ('ex_machine_leg_press', 160.0, 10),
    ('ex_machine_seated_leg_curl', 45.0, 12),
    ('ex_machine_standing_calf_raise', 80.0, 15),
  ],
};

/// About five months of push, pull, and legs.
Future<void> _seed(TestEnv env) async {
  final library = await _library(env);
  final starters = await env.routines.starterTemplates();
  final folder = await env.routines.createFolder('Push Pull Legs');
  for (final (name, folderId) in [
    ('Push', folder),
    ('Pull', folder),
    ('Legs', folder),
    ('Full Body A', null),
  ]) {
    final starter = starters.firstWhere((s) => s.routine.name == name);
    await env.routines.save(
      starter.copyWith(
        routine: Routine(
          id: name == 'Push' ? _routineId : starter.routine.id,
          name: name,
          notes: starter.routine.notes,
          folderId: folderId,
        ),
      ),
    );
  }
  final random = Random(7);
  var count = 0;
  for (var ago = 150; ago >= 0; ago--) {
    final day = DateTime(2025, 6, 4 - ago, 17, 40);
    final slot = switch (day.weekday) {
      DateTime.monday => 'Push',
      DateTime.wednesday => 'Pull',
      DateTime.friday => 'Legs',
      _ => null,
    };
    if (slot == null || random.nextInt(9) == 0) continue;
    final gain = 1 + count / 400;
    count++;
    await env.logWorkout(
      [
        for (final (i, (id, kg, reps)) in _days[slot]!.indexed)
          makeItem(
            library[id]!,
            [
              if (i == 0)
                makeSet(
                  id: 's${count}_${i}_w',
                  kg: (kg / 2 / 2.5).round() * 2.5,
                  reps: 10,
                  type: SetType.warmup,
                ),
              for (var s = 0; s < 3; s++)
                makeSet(
                  id: 's${count}_${i}_$s',
                  kg: (kg * gain / 2.5).round() * 2.5,
                  reps: max(1, reps - s + random.nextInt(2)),
                ),
            ],
            id: 'we${count}_$i',
            restSeconds: 120,
          ),
      ],
      startedAt: day,
      title: slot,
      durationS: 3000 + random.nextInt(1500),
    );
  }
  for (var i = 0; i < 14; i++) {
    await env.measurements.save(
      MeasurementEntry(
        day: epochDayOf(DateTime(2025, 6, 2 - i * 7)),
        values: {
          BodyMetric.bodyWeight: 78.4 + i * 0.25 + (i.isEven ? 0.3 : 0),
          if (i % 3 == 0) ...{
            BodyMetric.bodyFat: 15.5 + i * 0.1,
            BodyMetric.waist: 0.82 + i * 0.002,
            BodyMetric.chest: 1.02 - i * 0.001,
            BodyMetric.leftBiceps: 0.362,
            BodyMetric.rightBiceps: 0.368,
          },
        },
      ),
    );
  }
  // Gives the newest workout the ID that the scenes use.
  final newest = (await env.workouts.page(limit: 1)).single.workout.id;
  await env.db.customStatement('PRAGMA foreign_keys = OFF');
  for (final (table, column) in [
    ('workouts', 'id'),
    ('workout_exercises', 'workout_id'),
    ('personal_records', 'workout_id'),
  ]) {
    await env.db.customStatement(
      "UPDATE $table SET $column = '$_newestId' WHERE $column = '$newest'",
    );
  }
}

Future<void> _startLive(TestEnv env) async {
  final library = await _library(env);
  env.now = _now.subtract(const Duration(minutes: 23, seconds: 41));
  await env.active.startFromRoutine(_routineId);
  final copy = (await env.active.load())!;
  await env.active.deleteExercises([for (final e in copy.exercises) e.id]);
  final items = [
    makeItem(
      library[_benchId]!,
      [
        makeSet(id: 'l0', kg: 40, reps: 10, type: SetType.warmup),
        makeSet(id: 'l1', kg: 82.5, reps: 8, position: 1),
        makeSet(id: 'l2', done: false, position: 2),
        makeSet(id: 'l3', done: false, position: 3),
      ],
      id: 'live0',
      restSeconds: 150,
      notes: 'Pause on the chest. Keep the elbows in.',
    ),
    makeItem(
      library['ex_dumbbell_incline_bench_press']!,
      [
        for (var s = 0; s < 3; s++)
          makeSet(id: 'm$s', done: false, position: s),
      ],
      id: 'live1',
      position: 1,
      superset: 0,
    ),
    makeItem(
      library['ex_cable_triceps_pushdown']!,
      [
        for (var s = 0; s < 3; s++)
          makeSet(id: 'n$s', done: false, position: s),
      ],
      id: 'live2',
      position: 2,
      superset: 0,
    ),
    makeItem(
      library['ex_plank']!,
      [
        for (var s = 0; s < 2; s++)
          makeSet(id: 'p$s', done: false, position: s),
      ],
      id: 'live3',
      position: 3,
    ),
  ];
  await env.active.upsertExercises(items);
  await env.active.upsertSets({for (final e in items) e.id: e.sets});
  await env.active.saveRestTimer(
    RestTimerState(
      workoutId: copy.workout.id,
      workoutExerciseId: 'live0',
      setId: 'l1',
      endsAt: _now.add(const Duration(seconds: 96)),
      totalSeconds: 150,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  // A running timer never settles, so give every animation a fixed time.
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(entry['family']! as String);
    for (final font in (entry['fonts']! as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
  final sdk = _env['FLUTTER_ROOT'];
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    final bytes =
        File(
          '$sdk/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
        ).readAsBytesSync();
    roboto.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await roboto.load();
}

void main() {
  final out = Directory(_env['OUT'] ?? 'build/screens')
    ..createSync(recursive: true);
  final only = (_env['ONLY'] ?? '').split(',').where((s) => s.isNotEmpty);
  final scale = double.parse(_env['SCALE'] ?? '1');
  final scenes = [
    for (final s in _scenes)
      if (only.isEmpty || only.any(s.name.contains)) s,
  ];
  final themes = [
    for (final t in [ThemePreference.dark, ThemePreference.light])
      if (_env['THEME'] == null || _env['THEME'] == t.name) t,
  ];
  final temp = Directory.systemTemp.createTempSync('screens');
  final full = File('${temp.path}/full.db');
  final live = File('${temp.path}/live.db');
  final empty = File('${temp.path}/empty.db');

  setUpAll(() async {
    await _loadFonts();
    Future<void> create(File file, Future<void> Function(TestEnv)? seed) async {
      final env = await TestEnv.create(
        database: AppDatabase(_open(file)),
        overrides: [_realAssets],
      );
      await seed?.call(env);
      await env.dispose();
    }

    await create(empty, null);
    await create(full, _seed);
    full.copySync(live.path);
    await create(live, _startLive);
  });
  tearDownAll(() => temp.deleteSync(recursive: true));

  final images = <ThemePreference, List<ui.Image>>{};

  for (final theme in themes) {
    for (final scene in scenes) {
      testWidgets('${scene.name} ${theme.name}', (tester) async {
        tester.view
          ..devicePixelRatio = _ratio
          ..physicalSize = _size * _ratio
          ..padding = const FakeViewPadding(
            top: 32 * _ratio,
            bottom: 20 * _ratio,
          )
          ..viewPadding = const FakeViewPadding(
            top: 32 * _ratio,
            bottom: 20 * _ratio,
          );
        tester.platformDispatcher
          ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
            disableAnimations: true,
          )
          ..textScaleFactorTestValue = scale;
        debugDisableShadows = false;
        final file = (scene.empty
                ? empty
                : scene.live
                ? live
                : full)
            .copySync('${temp.path}/${scene.name}_${theme.name}.db');
        final env = await TestEnv.create(
          database: AppDatabase(_open(file)),
          settings: AppSettings(theme: theme, inlineStopwatch: true),
          overrides: [_realAssets],
        );
        try {
          env.now = _now;
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: env.container,
              child: YakadaApp(initialLocation: scene.path),
            ),
          );
          await _settle(tester);
          if (scene.live && scene.path == Routes.live) {
            expect(find.byType(LiveWorkoutScreen), findsOneWidget);
          }
          await scene.act?.call(tester, env);
          await _settle(tester);
          final layer =
              tester.binding.renderViews.first.debugLayer! as OffsetLayer;
          await tester.runAsync(() async {
            final image = await layer.toImage(Offset.zero & _size * _ratio);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            File(
              '${out.path}/${scene.name}_${theme.name}.png',
            ).writeAsBytesSync(bytes!.buffer.asUint8List());
            (images[theme] ??= []).add(image);
          });
        } finally {
          debugDisableShadows = true;
          env.container.read(restTimerProvider.notifier).skip();
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 5));
          await env.dispose();
          tester.view.reset();
          tester.platformDispatcher
            ..clearAccessibilityFeaturesTestValue()
            ..clearTextScaleFactorTestValue();
        }
        final error = tester.takeException();
        if (error != null) fail('${scene.name}: $error');
      });
    }
  }

  testWidgets('contact sheets', (tester) async {
    await tester.runAsync(() async {
      for (final MapEntry(key: theme, value: all) in images.entries) {
        for (var i = 0; i < all.length; i += 4) {
          final part = all.skip(i).take(4).toList();
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)
            ..drawColor(const Color(0xFF7090B0), BlendMode.src);
          for (final (j, image) in part.indexed) {
            canvas.drawImageRect(
              image,
              Offset.zero & _size * _ratio,
              Offset(j * (_size.width + 8), 0) & _size,
              Paint()..filterQuality = FilterQuality.medium,
            );
          }
          final sheet = await recorder.endRecording().toImage(
            (part.length * (_size.width + 8) - 8).toInt(),
            _size.height.toInt(),
          );
          final bytes = await sheet.toByteData(format: ui.ImageByteFormat.png);
          File(
            '${out.path}/sheet_${theme.name}_${'${i ~/ 4}'.padLeft(2, '0')}.png',
          ).writeAsBytesSync(bytes!.buffer.asUint8List());
        }
      }
    });
  });
}
