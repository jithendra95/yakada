import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/measurements/application/measurement_logic.dart';
import 'package:yakada/shared/shared.dart';

import '../../helpers/test_env.dart';

void main() {
  const metric = Formatters();
  const imperial = Formatters(
    weightUnit: WeightUnit.lb,
    lengthUnit: LengthUnit.inch,
  );

  test('typed text converts to stored units', () {
    expect(metricFromText(BodyMetric.bodyWeight, '80,5', metric), 80.5);
    expect(
      metricFromText(BodyMetric.bodyWeight, '100', imperial),
      closeTo(45.359237, 1e-9),
    );
    expect(metricFromText(BodyMetric.waist, '82.5', metric), 0.825);
    expect(
      metricFromText(BodyMetric.waist, '32', imperial),
      closeTo(0.8128, 1e-9),
    );
    expect(metricFromText(BodyMetric.bodyFat, '15', imperial), 15);
  });

  test('impossible values are rejected', () {
    for (final text in ['', '0', 'x', '.', '1.2.3']) {
      expect(metricFromText(BodyMetric.bodyWeight, text, metric), isNull);
    }
    expect(metricFromText(BodyMetric.bodyFat, '101', metric), isNull);
    expect(metricFromText(BodyMetric.waist, '500', metric), isNull);
    expect(metricFromText(BodyMetric.bodyWeight, '900', metric), isNull);
    expect(metricFromText(BodyMetric.bodyWeight, '900', imperial), isNotNull);
  });

  test('a change shows its sign, or nothing below display precision', () {
    String? change(double from, double to) =>
        changeText(BodyMetric.waist, from, to, metric);
    expect(change(0.80, 0.82), '+2 cm');
    expect(change(0.82, 0.80), '−2 cm');
    expect(change(0.80, 0.80001), isNull);
    expect(changeText(BodyMetric.bodyFat, 15, 14.5, metric), '−0.5%');
  });

  test('days outside the calendar fall back to today', () {
    expect(safeDay(null, today: 20000), 20000);
    expect(safeDay(19000, today: 20000), 19000);
    expect(safeDay(1 << 60, today: 20000), 20000);
    expect(safeDay(-(1 << 60), today: 20000), 20000);
  });

  test('placeholders use the newest value before the day', () {
    const entries = [
      MeasurementEntry(day: 30, values: {BodyMetric.bodyWeight: 83}),
      MeasurementEntry(day: 20, values: {BodyMetric.waist: 0.8}),
      MeasurementEntry(day: 10, values: {BodyMetric.bodyWeight: 81}),
    ];
    expect(valuesBefore(entries, 30), {
      BodyMetric.bodyWeight: 81.0,
      BodyMetric.waist: 0.8,
    });
    expect(valuesBefore(entries, 10), isEmpty);
  });

  test('removing a value keeps the rest of the day', () async {
    final env = await createEnv();
    final day = epochDayOf(env.now);
    await env.measurements.save(
      MeasurementEntry(
        day: day,
        values: const {BodyMetric.bodyWeight: 80, BodyMetric.waist: 0.8},
      ),
    );
    await removeReading(env.measurements, day, BodyMetric.waist);
    expect((await env.measurements.getDay(day))!.values, {
      BodyMetric.bodyWeight: 80.0,
    });
    await removeReading(env.measurements, day, BodyMetric.bodyWeight);
    expect(await env.measurements.getDay(day), isNull);
    await removeReading(env.measurements, day, BodyMetric.bodyWeight);
  });

  test('removing the last value keeps a note', () async {
    final env = await createEnv();
    await env.measurements.save(
      const MeasurementEntry(
        day: 20000,
        values: {BodyMetric.neck: 0.4},
        note: 'Ill',
      ),
    );
    await removeReading(env.measurements, 20000, BodyMetric.neck);
    expect((await env.measurements.getDay(20000))!.note, 'Ill');
  });
}
