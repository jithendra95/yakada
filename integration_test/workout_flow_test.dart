import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:yakada/app/app.dart';
import 'package:yakada/app/bootstrap.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/presentation/live_workout_screen.dart';
import 'package:yakada/features/live/presentation/minimised_workout_bar.dart';
import 'package:yakada/features/live/widgets/set_row.dart';

import '../test/helpers/fakes.dart';

/// The app on a database file that survives [stop].
class _App {
  _App(this._tester, this._file);

  final WidgetTester _tester;
  final File _file;
  AppDatabase? _db;
  late ProviderContainer container;

  Future<void> start() async {
    final db = _db = AppDatabase(NativeDatabase(_file));
    container = await bootstrap(
      database: db,
      // The system permission dialog would block the test.
      overrides: [
        notificationServiceProvider.overrideWithValue(
          FakeNotificationService(),
        ),
      ],
    );
    await _tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: YakadaApp(key: UniqueKey()),
      ),
    );
    await _tester.pumpAndSettle();
  }

  Future<void> stop() async {
    final db = _db;
    if (db == null) return;
    _db = null;
    await _tester.pumpWidget(const SizedBox.shrink());
    await _tester.pump();
    container.dispose();
    await db.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  setUp(() async => folder = await Directory.systemTemp.createTemp('flow'));
  tearDown(() => folder.delete(recursive: true));

  Future<_App> launch(WidgetTester tester) async {
    final app = _App(tester, File(p.join(folder.path, 'test.sqlite')));
    addTearDown(app.stop);
    await app.start();
    return app;
  }

  /// Starts an empty workout and logs one set of 60 kg × 8.
  Future<void> logBench(WidgetTester tester) async {
    await tester.tap(find.text('Start empty workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add exercise'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bench press barbell');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bench Press (Barbell)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add 1 exercise'));
    await tester.pumpAndSettle();
    final inputs = find.descendant(
      of: find.byType(SetRow).first,
      matching: find.byType(TextField),
    );
    await tester.enterText(inputs.at(0), '60');
    await tester.enterText(inputs.at(1), '8');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Set complete').first);
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsOneWidget);
  }

  testWidgets('a logged workout appears in the history', (tester) async {
    final semantics = tester.ensureSemantics();
    await launch(tester);
    await logBench(tester);

    await tester.tap(find.byTooltip('Minimise'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveWorkoutScreen), findsNothing);
    await tester.tap(find.byType(MinimisedWorkoutBar));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Heavy bench');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Heavy bench'));
    await tester.pumpAndSettle();
    expect(find.text('Bench Press (Barbell)'), findsWidgets);
    expect(find.textContaining('480'), findsWidgets);
    semantics.dispose();
  });

  testWidgets('a relaunch resumes the workout and its rest timer', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await launch(tester);
    await logBench(tester);
    final before = app.container.read(restTimerProvider)!;

    await app.stop();
    await app.start();

    // The database stores milliseconds.
    expect(
      app.container.read(restTimerProvider)?.endsAt.millisecondsSinceEpoch,
      before.endsAt.millisecondsSinceEpoch,
    );
    if (find.byType(LiveWorkoutScreen).evaluate().isEmpty) {
      await tester.tap(find.byType(MinimisedWorkoutBar));
      await tester.pumpAndSettle();
    }
    expect(find.text('Skip'), findsOneWidget);
    final inputs = tester.widgetList<TextField>(
      find.descendant(
        of: find.byType(SetRow).first,
        matching: find.byType(TextField),
      ),
    );
    expect([for (final i in inputs) i.controller!.text], ['60', '8']);
    semantics.dispose();
  });
}
