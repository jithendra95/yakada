import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/exercises/application/exercise_image_store.dart';
import 'package:yakada/features/exercises/application/exercise_providers.dart';
import 'package:yakada/features/exercises/presentation/exercise_form_screen.dart';
import 'package:yakada/features/exercises/presentation/exercise_picker_screen.dart';
import 'package:yakada/features/routines/presentation/workout_tab_screen.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/fakes.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

WorkoutSet _setFor(ExerciseType type) => makeSet(
  kg: type.fields.contains(SetField.weight) ? 20 : null,
  reps: type.fields.contains(SetField.reps) ? 5 : null,
  seconds: type.fields.contains(SetField.duration) ? 600 : null,
  metres: type.fields.contains(SetField.distance) ? 2000 : null,
);

void main() {
  test('history loads page after page without gaps or repeats', () async {
    final env = await createEnv();
    for (var i = 0; i < 25; i++) {
      await env.logWorkout([
        makeItem(bench, [makeSet(kg: 50, reps: 5)]),
      ], startedAt: fixtureNow.subtract(Duration(days: i)));
    }
    final provider = exerciseHistoryProvider(bench.id);
    env.container.listen(provider, (_, _) {});
    expect((await env.container.read(provider.future)).hasMore, isTrue);
    final notifier = env.container.read(provider.notifier);
    // The second call must not load the same page twice.
    await Future.wait([notifier.loadMore(), notifier.loadMore()]);
    final page = env.container.read(provider).requireValue;
    expect(page.sessions.map((s) => s.workoutId).toSet(), hasLength(25));
    expect(page.sessions, hasLength(25));
    expect(page.hasMore, isFalse);
  });

  group('picker', () {
    Future<Future<List<String>?>> open(
      WidgetTester tester, {
      bool single = false,
    }) async {
      await pumpApp(tester, initialLocation: Routes.workout);
      final result = pickExercises(
        tester.element(find.byType(WorkoutTabScreen)),
        single: single,
      );
      await tester.pumpAndSettle();
      return result;
    }

    Finder tile(Exercise e) => find.widgetWithText(ExerciseTile, e.name);

    testWidgets('keeps the add button above the keyboard', (tester) async {
      unawaited(await open(tester));
      await tester.tap(tile(bench));
      final keyboard = 300 * tester.view.devicePixelRatio;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final screen = tester.getSize(find.byType(ExercisePickerScreen));
      expect(
        tester.getBottomRight(find.byType(PrimaryButton)).dy,
        lessThanOrEqualTo(screen.height - 300),
      );
    });

    testWidgets('returns IDs in selection order, across searches', (
      tester,
    ) async {
      final result = await open(tester);
      await tester.enterText(find.byType(TextField), 'squat');
      await tester.pumpAndSettle();
      await tester.tap(tile(squat));
      await tester.enterText(find.byType(TextField), 'bench');
      await tester.pumpAndSettle();
      await tester.tap(tile(bench));
      await tester.enterText(find.byType(TextField), 'plank');
      await tester.pumpAndSettle();
      await tester.tap(tile(plank));
      await tester.pump();
      expect(find.text('Add 3 exercises'), findsOneWidget);
      await tester.tap(tile(plank));
      await tester.pump();
      await tester.tap(find.text('Add 2 exercises'));
      await tester.pumpAndSettle();
      expect(await result, [squat.id, bench.id]);
    });

    testWidgets('single mode returns on the first tap', (tester) async {
      final result = await open(tester, single: true);
      await tester.tap(tile(bench));
      await tester.pumpAndSettle();
      expect(await result, [bench.id]);
      expect(find.byType(ExercisePickerScreen), findsNothing);
    });
  });

  testWidgets('the picker shows recent exercises and filters', (tester) async {
    await pumpApp(
      tester,
      initialLocation: Routes.exercisePicker(),
      prepare:
          (env) => env.logWorkout([
            makeItem(plank, [makeSet(seconds: 60)]),
          ]),
    );
    expect(find.text('Recent'), findsOneWidget);
    await tester.tap(find.text('All equipment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Barbell').last);
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseTile), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No exercises found'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Recent'), findsOneWidget);
  });

  // One exercise per type.
  final byType = {for (final e in fixtureExercises) e.type: e};
  for (final MapEntry(key: type, value: exercise) in byType.entries) {
    testWidgets('detail of ${type.name} shows its metrics and records', (
      tester,
    ) async {
      await pumpApp(
        tester,
        initialLocation: Routes.exercise(exercise.id),
        prepare: (env) async {
          await env.measurements.save(
            const MeasurementEntry(
              day: 20000,
              values: {BodyMetric.bodyWeight: 80},
            ),
          );
          await env.logWorkout([
            makeItem(exercise, [_setFor(type)]),
          ]);
        },
      );
      final chips = tester.widget<FilterChipRow<ExerciseMetric>>(
        find.byType(FilterChipRow<ExerciseMetric>),
      );
      expect(chips.options, type.metrics);
      for (final metric in type.metrics) {
        chips.onSelected(metric);
        await tester.pumpAndSettle();
        expect(
          tester.widget<SimpleLineChart>(find.byType(SimpleLineChart)).points,
          hasLength(1),
          reason: metric.name,
        );
      }
      await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(
        find.byIcon(Icons.military_tech),
        findsNWidgets(type.recordKinds.length),
      );
      // The list builds its last card only after the first drag.
      await tester.drag(find.byType(ListView).first, const Offset(0, -1200));
      await tester.pumpAndSettle();
      expect(
        find.text('Best weight per rep count'),
        type == ExerciseType.weightReps ||
                type == ExerciseType.weightedBodyweight
            ? findsOneWidget
            : findsNothing,
      );
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(
        find.text(const Formatters().setLine(type, _setFor(type).values)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('detail handles an unused and an unknown exercise', (
    tester,
  ) async {
    await pumpApp(tester, initialLocation: Routes.exercise(bench.id));
    expect(find.text('No sets logged yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, initialLocation: Routes.exercise('nope'));
    expect(find.text('Exercise not found'), findsOneWidget);
  });

  group('form', () {
    testWidgets('needs a name and a muscle, then creates the exercise', (
      tester,
    ) async {
      final env = await pumpApp(
        tester,
        initialLocation: Routes.exercisePicker(),
      );
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Hip thrust');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseFormScreen), findsOneWidget);
      await tester.tap(find.text('Primary muscle'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.widgetWithText(ListTile, 'Glutes'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.widgetWithText(ListTile, 'Glutes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseFormScreen), findsNothing);
      final saved = env.container.read(exerciseIndexProvider).requireValue;
      final exercise = saved.search(query: 'hip thrust').single;
      expect(exercise.primaryMuscle, Muscle.glutes);
      expect(exercise.isCustom, isTrue);
      expect(find.text('Add 1 exercise'), findsOneWidget);
    });

    testWidgets('locks the type on edit and warns about lost changes', (
      tester,
    ) async {
      late String id;
      await pumpApp(
        tester,
        initialLocation: Routes.exercisePicker(),
        prepare: (env) async => id = await env.exercises.duplicate(bench.id),
      );
      await tester.tap(find.byTooltip('About ${bench.name} (copy)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(id, isNotEmpty);
      await tester.tap(find.text('Type'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Changed');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Changed'), findsOneWidget);
    });

    testWidgets('refuses a built-in exercise and offers a copy', (
      tester,
    ) async {
      await pumpApp(tester, initialLocation: Routes.exerciseEdit(bench.id));
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(find.text('${bench.name} (copy)'), findsOneWidget);
    });
  });

  group('form photos', () {
    late FakeImageStore images;
    late String id;

    /// Opens the edit form of an exercise with the photo `old`.
    Future<void> openForm(WidgetTester tester) async {
      images = FakeImageStore()..picks.addAll(['first', 'second']);
      await pumpApp(
        tester,
        initialLocation: Routes.exercisePicker(),
        overrides: [exerciseImageStoreProvider.overrideWithValue(images)],
        prepare: (env) async {
          id = await env.exercises.createCustom(
            const ExerciseDraft(
              name: 'Aaa',
              equipment: Equipment.other,
              type: ExerciseType.weightReps,
              primaryMuscle: Muscle.chest,
              imagePath: 'old',
            ),
          );
        },
      );
      final router = GoRouter.of(
        tester.element(find.byType(ExercisePickerScreen)),
      );
      unawaited(router.push(Routes.exerciseEdit(id)));
      await tester.pumpAndSettle();
    }

    Future<void> photo(WidgetTester tester, String action) async {
      await tester.tap(find.bySemanticsLabel('Change photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }

    testWidgets('a save releases every photo but the last', (tester) async {
      await openForm(tester);
      await photo(tester, 'Choose another photo');
      await photo(tester, 'Choose another photo');
      expect(images.released, isEmpty);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(images.released, unorderedEquals(['old', 'first']));
    });

    testWidgets('removing the photo releases it on save', (tester) async {
      await openForm(tester);
      await photo(tester, 'Remove photo');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(images.released, ['old']);
    });

    testWidgets('leaving releases only the new photo', (tester) async {
      await openForm(tester);
      await photo(tester, 'Choose another photo');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(images.released, ['first']);
    });
  });

  testWidgets('deleting a custom exercise archives and deselects it', (
    tester,
  ) async {
    late String id;
    final env = await pumpApp(
      tester,
      initialLocation: Routes.exercisePicker(),
      prepare: (env) async {
        id = await env.exercises.duplicate(bench.id);
        final copy = (await env.exercises.getById(id))!;
        await env.logWorkout([
          makeItem(copy, [makeSet(kg: 50, reps: 5)]),
        ]);
      },
    );
    await tester.tap(find.text('${bench.name} (copy)').first);
    await tester.pump();
    expect(find.text('Add 1 exercise'), findsOneWidget);
    await tester.tap(find.byTooltip('About ${bench.name} (copy)').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('${bench.name} (copy)'), findsNothing);
    expect(find.text('Add 1 exercise'), findsNothing);
    expect(
      find.text('Removed from the exercise list. Its history stays.'),
      findsOneWidget,
    );
    expect((await env.exercises.getById(id))!.isArchived, isTrue);
  });
}
