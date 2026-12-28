import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/app/tab_fade.dart';
import 'package:yakada/features/home/presentation/home_screen.dart';
import 'package:yakada/features/settings/presentation/settings_screen.dart';
import 'package:yakada/features/stats/widgets/held_async.dart';
import 'package:yakada/shared/shared.dart';
import 'package:yakada/shared/theme/app_theme.dart';

import '../helpers/pump_app.dart';

void main() {
  Widget host(Widget child, {bool reduced = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );

  group('Reveal', () {
    const child = SizedBox(height: 100);
    double height(WidgetTester tester) =>
        tester.getSize(find.byType(Reveal)).height;

    testWidgets('rests on the first build', (tester) async {
      await tester.pumpWidget(host(const Reveal(child: child)));
      expect(height(tester), 100);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('turns around without a jump', (tester) async {
      await tester.pumpWidget(host(const Reveal(child: child)));
      await tester.pumpWidget(host(const Reveal(isShown: false, child: child)));
      await tester.pump(const Duration(milliseconds: 50));
      final middle = height(tester);
      expect(middle, inExclusiveRange(0, 100));
      await tester.pumpWidget(host(const Reveal(child: child)));
      expect(height(tester), middle);
      await tester.pumpAndSettle();
      expect(height(tester), 100);
    });

    testWidgets('settles at once with reduced motion', (tester) async {
      await tester.pumpWidget(
        host(const Reveal(appear: true, child: child), reduced: true),
      );
      expect(height(tester), 100);
      await tester.pumpWidget(
        host(const Reveal(isShown: false, child: child), reduced: true),
      );
      expect(height(tester), 0);
    });
  });

  testWidgets('a tab fades in and keeps the state of the others', (
    tester,
  ) async {
    Widget tabs(int index) => MaterialApp(
      home: TabFade(
        currentIndex: index,
        children: const [
          Material(child: TextField()),
          Material(child: Text('two')),
        ],
      ),
    );
    double opacity() =>
        tester
            .widget<FadeTransition>(
              find
                  .descendant(
                    of: find.byType(TabFade),
                    matching: find.byType(FadeTransition),
                  )
                  .first,
            )
            .opacity
            .value;
    await tester.pumpWidget(tabs(0));
    expect(opacity(), 1);
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(tabs(1));
    await tester.pump(const Duration(milliseconds: 40));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    await tester.pumpWidget(tabs(0));
    await tester.pumpAndSettle();
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('held data fades in only after a wait', (tester) async {
    Widget held(AsyncValue<int> value) => MaterialApp(
      home: HeldAsync(value: value, onRetry: () {}, builder: (n) => Text('$n')),
    );
    double opacity() =>
        tester
            .widget<FadeTransition>(
              find.descendant(
                of: find.byType(AnimatedOpacity),
                matching: find.byType(FadeTransition),
              ),
            )
            .opacity
            .value;
    await tester.pumpWidget(held(const AsyncLoading()));
    await tester.pumpWidget(held(const AsyncData(1)));
    expect(opacity(), 0);
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(held(const AsyncData(1)));
    expect(opacity(), 1);
  });

  testWidgets('bars rise once, then move to new values', (tester) async {
    Widget chart(double value) => MaterialApp(
      theme: AppTheme.light(),
      home: SimpleBarChart(
        bars: [(label: 'a', value: value), (label: 'b', value: 8)],
        formatter: (v) => '$v',
      ),
    );
    BarChart bars() => tester.widget(find.byType(BarChart));
    double first() => bars().data.barGroups.first.barRods.first.toY;
    await tester.pumpWidget(chart(4));
    expect(first(), 0);
    await tester.pumpAndSettle();
    expect(first(), 4);
    await tester.pumpWidget(chart(6));
    expect(first(), 6);
    expect(bars().duration, greaterThan(Duration.zero));
    await tester.pumpAndSettle();
  });

  testWidgets('Android can drag a page back', (tester) async {
    await pumpApp(tester);
    useMotion(tester);
    GoRouter.of(
      tester.element(find.byType(HomeScreen)),
    ).push(Routes.settings).ignore();
    await tester.pumpAndSettle();
    Future<void> gesture(String method, [double? progress]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/backgesture',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(
            method,
            progress == null
                ? null
                : {
                  'touchOffset': [5.0, 300.0],
                  'progress': progress,
                  'swipeEdge': 0,
                },
          ),
        ),
        (_) {},
      );
      await tester.pump();
    }

    await gesture('startBackGesture', 0);
    await gesture('updateBackGestureProgress', 0.4);
    await gesture('cancelBackGesture');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await gesture('startBackGesture', 0);
    await gesture('updateBackGestureProgress', 0.4);
    await gesture('commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
