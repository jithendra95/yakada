import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/shared.dart';

import '../helpers/fixtures.dart';
import '../helpers/pump_app.dart';

/// Feeds changes back into the field, as a live row does.
class _Host extends StatefulWidget {
  const _Host(this.field);

  final SetField field;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  num? value;

  void set(num? v) => setState(() => value = v);

  @override
  Widget build(BuildContext context) => MetricInputField(
    field: widget.field,
    canonicalValue: value,
    placeholder: null,
    onChanged: set,
  );
}

void main() {
  group('MetricInputField', () {
    Future<_HostState> pump(
      WidgetTester tester,
      SetField field, {
      AppSettings settings = const AppSettings(),
    }) async {
      await pumpWidgetWithEnv(tester, _Host(field), settings: settings);
      return tester.state<_HostState>(find.byType(_Host));
    }

    String text(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    testWidgets('returns kilograms for pounds and keeps the typed text', (
      tester,
    ) async {
      final host = await pump(
        tester,
        SetField.weight,
        settings: const AppSettings(weightUnit: WeightUnit.lb),
      );
      await tester.enterText(find.byType(TextField), '135,');
      await tester.pump();
      expect(text(tester), '135,');
      expect(host.value, closeTo(61.23, 0.01));
      await tester.enterText(find.byType(TextField), '');
      expect(host.value, isNull);
    });

    testWidgets('takes external values and unit changes', (tester) async {
      final host = await pump(tester, SetField.weight);
      host.set(100);
      await tester.pump();
      expect(text(tester), '100');
      final env = tester.element(find.byType(_Host));
      final container = ProviderScope.containerOf(env);
      await container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(weightUnit: WeightUnit.lb));
      await tester.pump();
      expect(text(tester), '220.46');
      expect(host.value, 100);
    });

    testWidgets('fills durations from the right', (tester) async {
      final host = await pump(tester, SetField.duration);
      await tester.enterText(find.byType(TextField), '90');
      expect(text(tester), '0:90');
      expect(host.value, 90);
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(text(tester), '1:30');
    });

    testWidgets('rejects letters and a second separator', (tester) async {
      final host = await pump(tester, SetField.weight);
      await tester.enterText(find.byType(TextField), '12.5');
      await tester.enterText(find.byType(TextField), '12.5.1');
      expect(text(tester), '12.5');
      expect(host.value, 12.5);
    });
  });

  testWidgets('set rows and headers fit every type on a small phone', (
    tester,
  ) async {
    await pumpWidgetWithEnv(
      tester,
      SingleChildScrollView(
        child: Column(
          children: [
            for (final type in ExerciseType.values) ...[
              SetGridHeader(
                type: type,
                showPrevious: true,
                showRpe: true,
                showCheck: true,
              ),
              SetGrid(
                type: type,
                badge: const SetTypeBadge(type: SetType.warmup),
                previous: const Text('100 kg × 5'),
                rpe: const Text('8.5'),
                check: const Icon(Icons.check),
                fields: [
                  for (final field in type.fields)
                    MetricInputField(
                      field: field,
                      canonicalValue: null,
                      placeholder: 10,
                      onChanged: (_) {},
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    usePhoneSize(tester, size: const Size(320, 568));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('+KG'), findsOneWidget);
    expect(find.text('W'), findsNWidgets(8));
  });

  testWidgets('sheets return the choice', (tester) async {
    late BuildContext context;
    await pumpWidgetWithEnv(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );

    final type = showSetTypeSheet(context, current: SetType.normal);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drop set'));
    await tester.pumpAndSettle();
    expect(await type, (type: SetType.drop, delete: false));

    final rpe = showRpeSheet(context, current: 8);
    await tester.pumpAndSettle();
    await tester.tap(find.text('9.5'));
    await tester.pumpAndSettle();
    expect(find.text('Maybe a little more weight'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(await rpe, (rpe: 9.5));

    final rest = showDurationPicker(
      context,
      initialSeconds: 92,
      secondInterval: 5,
      allowOff: true,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(await rest, 90);

    final confirmed = confirmDialog(context, title: 'Delete?');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(await confirmed, isFalse);
  });

  for (final brightness in Brightness.values) {
    testWidgets('general widgets and charts render in ${brightness.name}', (
      tester,
    ) async {
      ChartPoint point(int day, double value) =>
          ChartPoint(date: DateTime(2025, 6, day), value: value);
      String kg(double v) => '${formatDecimal(v)} kg';
      final tapped = <ChartPoint>[];
      await pumpWidgetWithEnv(
        tester,
        brightness: brightness,
        ListView(
          children: [
            SimpleLineChart(
              points: [point(1, 80), point(8, 85), point(20, 82.5)],
              formatter: kg,
              onTap: tapped.add,
              height: 120,
            ),
            SimpleLineChart(points: [point(1, 80)], formatter: kg, height: 80),
            SimpleLineChart(points: const [], formatter: kg, height: 40),
            SimpleBarChart(
              bars: [
                for (var i = 0; i < 12; i++) (label: 'W$i', value: i * 1.0),
              ],
              formatter: kg,
              height: 100,
            ),
            const SectionHeader('Title', action: Icon(Icons.add)),
            const AppCard(child: StatTile(label: 'Sets', value: '12')),
            const ExerciseTile(exercise: bench),
            const Row(children: [MuscleChip(Muscle.chest, isPrimary: true)]),
            FilterChipRow(
              options: StatsBucket.values,
              selected: StatsBucket.week,
              labelOf: (b) => b.name,
              onSelected: (_) {},
            ),
            const PrimaryButton(label: 'Save', onPressed: null, isBusy: true),
            const RecordMedal(kinds: [RecordKind.bestE1rm]),
          ],
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('No data yet'), findsOneWidget);

      final chart = tester.getRect(find.byType(SimpleLineChart).first);
      await tester.tapAt(Offset(chart.right - 1, chart.top + 60));
      await tester.pump();
      expect(tapped, [point(20, 82.5)]);
    });
  }
}
