import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/live_workout_controller.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/widgets/exercise_card.dart';
import 'package:yakada/features/live/widgets/item_motion.dart';
import 'package:yakada/features/live/widgets/rest_dock.dart';
import 'package:yakada/features/live/widgets/set_row.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

const _frame = Duration(milliseconds: 16);

void main() {
  Future<TestEnv> openLogger(
    WidgetTester tester,
    List<WorkoutExercise> items, {
    bool moves = true,
  }) async {
    final env = await pumpApp(
      tester,
      prepare: (env) async {
        await env.active.startEmpty();
        final placed = [
          for (final (i, e) in items.indexed)
            e.copyWith(
              position: i,
              sets: [
                for (final (j, s) in e.sets.indexed) s.copyWith(position: j),
              ],
            ),
        ];
        await env.active.upsertExercises(placed);
        await env.active.upsertSets({for (final e in placed) e.id: e.sets});
      },
    );
    if (moves) useMotion(tester);
    await tester.pump();
    return env;
  }

  LiveWorkoutController live(TestEnv env) =>
      env.container.read(liveWorkoutProvider.notifier);
  Finder row(String id) =>
      find.byWidgetPredicate((w) => w is SetRow && w.setId == id);
  double shown(WidgetTester tester, Finder child) =>
      tester
          .getSize(
            find.ancestor(of: child, matching: find.byType(Reveal)).first,
          )
          .height;
  double cardHeight(WidgetTester tester) =>
      tester.getSize(find.byType(ExerciseCard).first).height;
  Finder input(String id) =>
      find.descendant(of: row(id), matching: find.byType(TextField)).first;

  /// The write queue and the snack bar own timers.
  Future<void> drain(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 6));

  testWidgets('a new set grows in, and typing in another row survives', (
    tester,
  ) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', done: false)]),
    ]);
    // A restored row opens at full height.
    expect(shown(tester, row('a')), greaterThanOrEqualTo(48));
    await tester.tapAt(tester.getCenter(input('a')));
    await tester.pumpAndSettle();
    await tester.enterText(input('a'), '62.5');
    final before = cardHeight(tester);

    live(env).insertWarmups(
      env.container.read(liveWorkoutProvider).value!.exerciseOrder.single,
      const [SetValues(weightKg: 20, reps: 5)],
    );
    await tester.pump();
    expect(cardHeight(tester), before);
    await tester.pump(const Duration(milliseconds: 60));
    expect(cardHeight(tester), inExclusiveRange(before, before + 48));
    final field = tester.widget<TextField>(input('a'));
    expect(field.controller!.text, '62.5');
    expect(field.focusNode!.hasFocus, isTrue);
    await tester.pump(const Duration(milliseconds: 200));
    expect(cardHeight(tester), greaterThanOrEqualTo(before + 48));
    await drain(tester);
  });

  testWidgets('a deleted set closes its gap, and Undo grows it back', (
    tester,
  ) async {
    final env = await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', done: false),
        makeSet(id: 'b', done: false),
      ]),
    ]);
    final full = cardHeight(tester);
    final height = shown(tester, row('a'));
    final removed = live(env).removeSet('a')!;
    await tester.pump();
    expect(row('a'), findsNothing);
    expect(cardHeight(tester), full);
    await tester.pump(const Duration(milliseconds: 60));
    expect(cardHeight(tester), inExclusiveRange(full - height, full));
    await tester.pump(const Duration(milliseconds: 200));
    expect(cardHeight(tester), full - height);
    live(env).undoRemoveSet(removed);
    await tester.pump();
    expect(cardHeight(tester), full - height);
    await tester.pump(_frame);
    await tester.pump(const Duration(milliseconds: 200));
    expect(cardHeight(tester), full);
    await drain(tester);
  });

  testWidgets('a swiped set does not collapse twice', (tester) async {
    await openLogger(tester, [
      makeItem(bench, [
        makeSet(id: 'a', done: false),
        makeSet(id: 'b', done: false),
      ]),
    ]);
    final full = cardHeight(tester);
    final height = shown(tester, row('a'));
    await tester.drag(row('a'), const Offset(-380, 0));
    while (row('a').evaluate().isNotEmpty) {
      await tester.pump(_frame);
    }
    expect(cardHeight(tester), closeTo(full - height, 4));
    await drain(tester);
  });

  testWidgets('exercises grow in, close, and stay still on a scroll', (
    tester,
  ) async {
    final env = await openLogger(tester, [
      for (var i = 0; i < 8; i++)
        makeItem(bench, [makeSet(id: 's$i', done: false)]),
    ]);
    final order = env.container.read(liveWorkoutProvider).value!.exerciseOrder;
    final top = tester.getTopLeft(row('s1')).dy;
    live(env).removeExercise(order.first);
    await tester.pump();
    expect(tester.getTopLeft(row('s1')).dy, top);
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(row('s1')).dy, lessThan(top));
    await tester.pump(const Duration(milliseconds: 200));

    // The list builds this card later, so it must have its full height.
    await live(env).addExercises([squat.id]);
    await tester.pump();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pump();
    final last = env.container.read(liveWorkoutProvider).value!;
    final added = row(last.exercises[last.exerciseOrder.last]!.setIds.single);
    expect(shown(tester, added), greaterThanOrEqualTo(48));
    await drain(tester);
  });

  testWidgets('the rest dock slides in and keeps its time on the way out', (
    tester,
  ) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', done: false)]),
    ]);
    final rest = env.container.read(restTimerProvider.notifier);
    expect(find.byType(RestDock), findsNothing);
    rest.start(workoutId: 'w', workoutExerciseId: 'e', seconds: 90);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final partial = shown(tester, find.byType(RestDock));
    await tester.pump(const Duration(milliseconds: 200));
    final full = shown(tester, find.byType(RestDock));
    expect(partial, inExclusiveRange(0, full));
    rest.skip();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Skip'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byType(RestDock), findsNothing);
    await drain(tester);
  });

  testWidgets('reduced motion settles in one frame', (tester) async {
    final env = await openLogger(tester, [
      makeItem(bench, [makeSet(id: 'a', done: false)]),
    ], moves: false);
    final height = shown(tester, row('a'));
    final full = cardHeight(tester);
    live(env).addSet(
      env.container.read(liveWorkoutProvider).value!.exerciseOrder.single,
    );
    await tester.pump();
    expect(cardHeight(tester), full + height);
    live(env).removeSet('a');
    await tester.pump();
    expect(cardHeight(tester), full);
    expect(find.byType(ClosingGap), findsNothing);
    await drain(tester);
  });

  testWidgets('another list or another order does not move', (tester) async {
    final motion = ItemMotion();
    List<String> update(List<String> ids) => [
      for (final e in motion.update(ids, isEnabled: true)) e.id,
    ];
    expect(update(['a', 'b']), ['a', 'b']);
    expect(motion.isEntering('a'), isFalse);
    expect(update(['b', 'a']), ['b', 'a']);
    expect(motion.isEntering('a'), isFalse);
    expect(update(['x', 'y']), ['x', 'y']);
    expect(motion.isEntering('x'), isFalse);
    update(['x', 'z', 'y']);
    expect(motion.isEntering('z'), isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(motion.isEntering('z'), isFalse);
  });
}
