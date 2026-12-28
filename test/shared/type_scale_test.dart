import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/main.dart' show fontLicense;
import 'package:yakada/shared/theme/app_theme.dart';

import '../helpers/fixtures.dart';
import '../helpers/pump_app.dart';

void main() {
  for (final theme in [AppTheme.light(), AppTheme.dark()]) {
    final text = theme.textTheme;
    final styles = [
      text.displayLarge, text.displayMedium, text.displaySmall, //
      text.headlineLarge, text.headlineMedium, text.headlineSmall,
      text.titleLarge, text.titleMedium, text.titleSmall,
      text.bodyLarge, text.bodyMedium, text.bodySmall,
      text.labelLarge, text.labelMedium, text.labelSmall,
    ];

    test('${theme.brightness.name} text uses Inter at 700 or lighter', () {
      for (final style in styles) {
        expect(style?.fontFamily, AppTheme.fontFamily);
        expect(style?.fontWeight?.value, lessThanOrEqualTo(700));
        expect(style?.fontSize, inInclusiveRange(11, 40));
      }
      for (final style in [
        theme.appBarTheme.titleTextStyle,
        theme.navigationBarTheme.labelTextStyle?.resolve({}),
        theme.snackBarTheme.contentTextStyle,
      ]) {
        expect(style?.fontFamily, AppTheme.fontFamily);
      }
    });
  }

  testWidgets('the licence page includes the font licence', (tester) async {
    final entry = (await tester.runAsync(() => fontLicense().first))!;
    expect(entry.packages, ['Inter']);
    expect(
      entry.paragraphs.map((p) => p.text).join(' '),
      contains('SIL OPEN FONT LICENSE'),
    );
  });

  group('text at twice the size fits', () {
    // The test font is wider than Inter and would overflow by itself.
    setUpAll(() async {
      final inter = FontLoader(AppTheme.fontFamily);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
      }
      await inter.load();
    });

    for (final route in [
      Routes.home,
      Routes.workout,
      Routes.exercisePicker(),
      Routes.profile,
      Routes.stats,
      Routes.calendar,
      Routes.measurements,
      Routes.settings,
      Routes.live,
      Routes.finishWorkout,
    ]) {
      testWidgets(route, (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          initialLocation: route,
          prepare: (env) async {
            final items = [
              makeItem(bench, [
                makeSet(kg: 82.5, reps: 8),
                makeSet(id: 's2', kg: 102.5, reps: 12, position: 1),
              ]),
            ];
            await env.logWorkout(items);
            if (route.startsWith(Routes.live)) {
              await env.active.startEmpty();
              final live = [
                makeItem(bench, [
                  makeSet(id: 'n1', kg: 82.5, reps: 8),
                  makeSet(id: 'n2', done: false, position: 1),
                ], id: 'live'),
              ];
              await env.active.upsertExercises(live);
              await env.active.upsertSets({'live': live.first.sets});
            }
          },
        );
        // An overflow throws, which fails the test.
        expect(find.byType(Scaffold), findsWidgets);
        final list = find.byType(Scrollable).hitTestable();
        await tester.drag(list.first, const Offset(0, -600));
        await tester.pumpAndSettle();
      });
    }
  });
}
