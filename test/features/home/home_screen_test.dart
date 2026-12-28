import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/history/application/history_pager.dart';
import 'package:yakada/features/history/widgets/workout_card.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/big_history.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('first run starts a starter routine and saves it once', (
    tester,
  ) async {
    final env = await pumpApp(tester);
    expect(find.text('Start empty workout'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Start'));
    // The live logger owns running clocks, so do not wait for it to settle.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final active = await env.active.load();
    expect(active!.exercises.map((e) => e.exercise.id), [bench.id, plank.id]);
    final routines = await env.routines.watchRoutines().first;
    expect(routines.map((r) => r.routine.name), ['Push']);
  });

  testWidgets('a card shows the totals and the first exercises', (
    tester,
  ) async {
    await pumpApp(
      tester,
      settings: const AppSettings(weightUnit: WeightUnit.lb),
      prepare: (env) async {
        await env.logWorkout(
          [
            makeItem(bench, [
              makeSet(kg: 20, reps: 5, type: SetType.warmup),
              makeSet(kg: 100, reps: 10),
            ]),
          ],
          title: 'Push day',
          durationS: 3900,
        );
      },
    );
    final card = find.byType(WorkoutCard);
    Finder inCard(String text) =>
        find.descendant(of: card, matching: find.text(text));
    expect(inCard('Push day'), findsOneWidget);
    expect(inCard('Today, 18:00'), findsOneWidget);
    expect(inCard('1 h 5 min'), findsOneWidget);
    expect(inCard('2,205 lb'), findsOneWidget);
    expect(inCard('2 × Bench Press (Barbell)'), findsOneWidget);
    expect(find.byType(ExerciseThumbnail), findsOneWidget);
    expect(find.text('1-week streak'), findsOneWidget);
  });

  testWidgets('scrolling loads older workouts and builds few cards', (
    tester,
  ) async {
    final env = await pumpApp(
      tester,
      prepare: (env) => insertBigHistory(env.db, workouts: 200),
    );
    int loaded() =>
        env.container.read(historyPagerProvider).requireValue.items.length;
    expect(loaded(), 30);
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2500));
      await tester.pumpAndSettle();
    }
    expect(loaded(), greaterThan(60));
    expect(find.byType(WorkoutCard).evaluate().length, lessThan(12));
  });
}
