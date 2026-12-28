import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/pump_app.dart';

void main() {
  final today = epochDayOf(fixtureNow);
  Finder field(BodyMetric metric) => find.byKey(ValueKey(metric));
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  }

  testWidgets('an edit keeps the exact values of untouched fields', (
    tester,
  ) async {
    const exact = 80.123456789;
    final env = await pumpApp(
      tester,
      initialLocation: Routes.measurements,
      settings: const AppSettings(weightUnit: WeightUnit.lb),
      prepare:
          (env) => env.measurements.save(
            MeasurementEntry(
              day: today,
              values: const {BodyMetric.bodyWeight: exact},
            ),
          ),
    );
    await tester.tap(find.text('Add entry'));
    await tester.pumpAndSettle();
    expect(find.text('Edit entry'), findsOneWidget);
    await tester.enterText(field(BodyMetric.neck), '40');
    await tester.pump();
    await save(tester);
    expect(find.text('Measurements'), findsOneWidget);
    expect((await env.measurements.getDay(today))!.values, {
      BodyMetric.bodyWeight: exact,
      BodyMetric.neck: 0.4,
    });
  });

  testWidgets('an impossible value is not saved, and leaving asks first', (
    tester,
  ) async {
    final env = await pumpApp(tester, initialLocation: Routes.measurements);
    expect(find.text('No measurements yet'), findsOneWidget);
    await tester.tap(find.text('Add entry'));
    await tester.pumpAndSettle();
    await tester.enterText(field(BodyMetric.bodyFat), '150');
    await tester.pump();
    await save(tester);
    expect(find.text('Check the marked values.'), findsOneWidget);
    expect(await env.measurements.getDay(today), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('150'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('No measurements yet'), findsOneWidget);
  });

  testWidgets('typed values move to another day', (tester) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.measurements,
      prepare:
          (env) => env.measurements.save(
            MeasurementEntry(
              day: today - 1,
              values: const {BodyMetric.waist: 0.8},
            ),
          ),
    );
    await tester.tap(find.text('Add entry'));
    await tester.pumpAndSettle();
    await tester.enterText(field(BodyMetric.bodyWeight), '81');
    await tester.pump();
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    // Today is 2 June, so yesterday needs the previous month.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('31'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('31 May 2025'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await save(tester);
    expect((await env.measurements.getDay(today - 1))!.values, {
      BodyMetric.bodyWeight: 81.0,
      BodyMetric.waist: 0.8,
    });
    expect(await env.measurements.getDay(today), isNull);
  });

  testWidgets('a value is deleted only after confirmation', (tester) async {
    final env = await pumpApp(
      tester,
      initialLocation: Routes.measurementMetric(BodyMetric.bodyWeight),
      prepare:
          (env) => env.measurements.save(
            MeasurementEntry(
              day: today,
              values: const {BodyMetric.bodyWeight: 80},
            ),
          ),
    );
    Future<void> delete(String answer) async {
      await tester.tap(find.byTooltip('More for 2 Jun 2025'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete value'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await delete('Cancel');
    expect(await env.measurements.getDay(today), isNotNull);
    await delete('Delete');
    expect(await env.measurements.getDay(today), isNull);
    expect(find.text('No entries yet'), findsOneWidget);
  });

  for (final (path, title) in [
    ('/measurements/metric/wingspan', 'No measurements yet'),
    ('/measurements/entry?day=soon', 'Today'),
    ('/measurements/entry?day=999999999999999', 'Today'),
    ('/measurements/entry?day=-999999999', 'Today'),
  ]) {
    testWidgets('$path opens safely', (tester) async {
      await pumpApp(tester, initialLocation: path);
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
