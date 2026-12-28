import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/app.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/exercises/application/exercise_image_store.dart';
import 'package:yakada/features/settings/data/file_gateway.dart';

import '../../helpers/fakes.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

class FakeFiles implements FileGateway {
  final Map<String, String> saved = {};
  String? picked;

  @override
  Future<bool> save(String name, String content) async {
    saved[name] = content;
    return true;
  }

  @override
  Future<void> share(String name, String content, {Rect? origin}) async =>
      saved[name] = content;

  @override
  Future<String?> pickText() async => picked;
}

void main() {
  AppSettings settings(TestEnv env) => env.container.read(settingsProvider);

  Future<void> log(TestEnv env) => env.logWorkout([
    makeItem(bench, [makeSet(kg: 62.123456, reps: 5)]),
  ]);

  testWidgets('a unit switch changes no stored value', (tester) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.settings,
      prepare: log,
    );
    Future<Object?> weights() async =>
        (await env.db.select(env.db.workoutSets).get()).toString();
    final before = await weights();
    await tester.tap(find.text('lb'));
    await tester.pumpAndSettle();
    expect(settings(env).weightUnit, WeightUnit.lb);
    expect(
      (await env.container.read(settingsRepositoryProvider).load()).weightUnit,
      WeightUnit.lb,
    );
    expect(await weights(), before);
  });

  testWidgets('the alert test explains a denied permission', (tester) async {
    final env = await pumpApp(tester, initialLocation: Routes.settings);
    env.notifications.permission = false;
    await tester.tap(find.text('Test the alert'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Notifications are off'), findsOneWidget);
    expect(env.notifications.pending, isNull);
    env.notifications.permission = true;
    await tester.tap(find.text('Test the alert'));
    await tester.pumpAndSettle();
    expect(env.notifications.pending, isNotNull);
  });

  testWidgets('a test never replaces the alert of a workout', (tester) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.settings,
      prepare: (env) => env.active.startEmpty(),
    );
    await tester.tap(find.text('Test the alert'));
    await tester.pumpAndSettle();
    expect(env.notifications.permissionRequests, 0);
    expect(env.notifications.pending, isNull);
  });

  testWidgets('calculators edit one unit and keep a default bar', (
    tester,
  ) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.settingsCalculators,
    );
    await tester.tap(find.byTooltip('Remove 20 kg').first);
    await tester.pumpAndSettle();
    expect(settings(env).calculators.kg.selectedBar, 15);

    await tester.tap(find.byTooltip('Add a plate'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '25');
    await tester.tap(find.text('Add').last);
    await tester.pump();
    expect(find.text('You already have this weight.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0,5');
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();
    expect(settings(env).calculators.kg.plates.last, 0.5);
    expect(settings(env).calculators.lb, PlateSet.lbDefaults);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset').last);
    await tester.pumpAndSettle();
    expect(settings(env).calculators, const CalculatorSettings());
  });

  group('data screen', () {
    late TestEnv env;
    late FakeFiles files;
    late FakeImageStore images;

    Future<void> pumpData(
      WidgetTester tester, {
      Future<void> Function(TestEnv)? prepare,
    }) async {
      usePhoneSize(tester);
      files = FakeFiles();
      images = FakeImageStore();
      env = await TestEnv.create(
        overrides: [
          fileGatewayProvider.overrideWithValue(files),
          exerciseImageStoreProvider.overrideWithValue(images),
        ],
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await env.dispose();
      });
      await log(env);
      await prepare?.call(env);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: env.container,
          child: const YakadaApp(initialLocation: Routes.settingsData),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets('backup, delete all, and restore', (tester) async {
      await pumpData(tester);
      await tap(tester, 'Create a backup');
      await tap(tester, 'Save to this device');
      expect(files.saved.keys, ['yakada-backup-2025-06-02.json']);

      await tap(tester, 'Delete all data');
      expect(find.textContaining('1 workout,'), findsOneWidget);
      await tap(tester, 'Cancel');
      expect(await env.workouts.count(), 1);
      expect(images.deleteAllCalls, 0);
      await tap(tester, 'Delete all data');
      await tap(tester, 'Delete everything');
      expect(await env.workouts.count(), 0);
      expect(images.deleteAllCalls, 1);

      files.picked = files.saved.values.single;
      await tap(tester, 'Restore a backup');
      expect(find.textContaining('has 1 workout, 0 routines'), findsOneWidget);
      await tap(tester, 'Cancel');
      expect(await env.workouts.count(), 0);
      await tap(tester, 'Restore a backup');
      await tap(tester, 'Replace my data');
      expect(await env.workouts.count(), 1);
      expect(find.text('Backup restored.'), findsOneWidget);
    });

    testWidgets('a foreign file shows why it fails', (tester) async {
      await pumpData(tester);
      files.picked = 'Not JSON';
      await tap(tester, 'Restore a backup');
      expect(find.text('This file is not a Yakada backup.'), findsOneWidget);
      expect(find.text('Replace my data'), findsNothing);
    });

    testWidgets('a workout in progress blocks restore, import, and delete', (
      tester,
    ) async {
      await pumpData(tester, prepare: (env) => env.active.startEmpty());
      expect(
        find.text('Finish or discard your workout first'),
        findsNWidgets(3),
      );
      await tap(tester, 'Delete all data');
      expect(find.text('Delete everything'), findsNothing);
    });
  });
}
