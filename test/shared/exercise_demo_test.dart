import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/demo/figure_painter.dart';
import 'package:yakada/shared/shared.dart';

import '../helpers/fixtures.dart';
import '../helpers/pump_app.dart';

void main() {
  const custom = Exercise(
    id: 'mine',
    name: 'My lift',
    equipment: Equipment.other,
    type: ExerciseType.weightReps,
    primaryMuscle: Muscle.chest,
    isCustom: true,
  );

  /// The height of the hand, which moves during a bench press.
  double handHeight(WidgetTester tester) =>
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<FigurePainter>()
          .single
          .skeleton()
          .arm
          .end
          .dy;

  Future<bool> moves(WidgetTester tester) async {
    final before = handHeight(tester);
    await tester.pump(const Duration(milliseconds: 500));
    return (handHeight(tester) - before).abs() > 0.5;
  }

  Widget still(Widget child) => Builder(
    builder:
        (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child,
        ),
  );

  testWidgets('loops, and a tap pauses and resumes it', (tester) async {
    await pumpWidgetWithEnv(tester, const Center(child: ExerciseDemo(bench)));
    final start = handHeight(tester);
    expect(await moves(tester), isTrue);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(handHeight(tester), closeTo(start, 0.5));

    await tester.tap(find.byType(ExerciseDemo));
    await tester.pump();
    expect(await moves(tester), isFalse);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Demo of ${bench.name}')),
      matchesSemantics(
        label: 'Demo of ${bench.name}',
        value: 'Paused',
        isButton: true,
        hasTapAction: true,
        onTapHint: 'play',
      ),
    );
    await tester.tap(find.byType(ExerciseDemo));
    await tester.pump();
    expect(await moves(tester), isTrue);
  });

  testWidgets('reduced motion steps through the positions', (tester) async {
    await pumpWidgetWithEnv(
      tester,
      Center(child: still(const ExerciseDemo(bench))),
    );
    final top = handHeight(tester);
    expect(await moves(tester), isFalse);
    await tester.tap(find.byType(ExerciseDemo));
    await tester.pump();
    expect(handHeight(tester), lessThan(top - 10));
    expect(await moves(tester), isFalse);
    await tester.tap(find.byType(ExerciseDemo));
    await tester.pump();
    expect(handHeight(tester), top);
  });

  testWidgets('stops off screen and below another route', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pumpWidgetWithEnv(
      tester,
      SingleChildScrollView(
        controller: scroll,
        child: const Column(
          children: [ExerciseDemo(bench), SizedBox(height: 3000)],
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isTrue);
    scroll.jumpTo(1500);
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    scroll.jumpTo(0);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);

    final navigator = Navigator.of(tester.element(find.byType(ExerciseDemo)));
    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    // This settles only if the demo stops.
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('exercises without a demo or photo show the fallback', (
    tester,
  ) async {
    expect(hasDemo(custom.id), isFalse);
    expect(hasDemo(bench.id), isTrue);
    await pumpWidgetWithEnv(
      tester,
      const Column(
        children: [
          ExerciseDemo(custom, fallback: Text('none')),
          ExerciseDemoImage(custom, fallback: Text('small')),
          ExerciseDemoImage(bench, fallback: Text('unused')),
        ],
      ),
    );
    expect(find.text('none'), findsOneWidget);
    expect(find.text('small'), findsOneWidget);
    expect(find.text('unused'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
