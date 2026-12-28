import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/core/epoch_day.dart';
import 'package:yakada/data/backup/csv_export.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';

List<List<dynamic>> parse(String csv) =>
    const CsvToListConverter(shouldParseNumbers: false).convert(csv);

void main() {
  test('quotes separators, quotes, and line breaks', () {
    const cells = ['a,b', 'say "hi"', 'two\nlines', 'cr\rhere', 'plain'];
    final csv = toCsv([cells]);
    expect(csv, '"a,b","say ""hi""","two\nlines","cr\rhere",plain');
    expect(parse(csv).single, cells);
  });

  test('text that looks like a formula loses its effect', () {
    expect(csvText('=SUM(A1)'), "'=SUM(A1)");
    expect(csvText('+1'), "'+1");
    expect(csvText('-1'), "'-1");
    expect(csvText('@cmd'), "'@cmd");
    expect(csvText('  =1'), "'  =1");
    expect(csvText('\t=1'), "'\t=1");
    expect(csvText('Bench = good'), 'Bench = good');
    expect(csvText(''), isNull);
  });

  test(
    'workouts export one row per completed set in the chosen units',
    () async {
      final env = await createEnv(
        settings: const AppSettings(weightUnit: WeightUnit.lb),
      );
      await env.logWorkout(
        [
          makeItem(bench, [
            makeSet(kg: 45.359237, reps: 5, type: SetType.warmup),
            makeSet(kg: 62.5, reps: 3),
          ], notes: '=evil()'),
          makeItem(running, [makeSet(metres: 5000, seconds: 1500)]),
        ],
        title: 'Push, "heavy"',
        durationS: 3000,
      );
      await env.active.startEmpty();

      final rows = parse(
        await env.container.read(backupServiceProvider).workoutsCsv(),
      );
      final header = rows.first.cast<String>();
      String cell(int row, String column) =>
          rows[row][header.indexOf(column)] as String;
      expect(rows, hasLength(4));
      expect(cell(1, 'Date'), '2025-06-02');
      expect(cell(1, 'Start time'), '18:00');
      expect(cell(1, 'Workout'), 'Push, "heavy"');
      expect(cell(1, 'Duration (min)'), '50');
      expect(cell(1, 'Exercise notes'), "'=evil()");
      expect(cell(1, 'Weight (lb)'), '100');
      expect(cell(1, 'Set type'), 'warmup');
      expect(cell(2, 'Set'), '2');
      expect(cell(2, 'Weight (lb)'), '137.789');
      expect(cell(3, 'Exercise'), 'Running');
      expect(cell(3, 'Set'), '1');
      expect(cell(3, 'Distance (km)'), '5');
      expect(cell(3, 'Weight (lb)'), '');
    },
  );

  test('measurements export one row per day, oldest first', () async {
    final env = await createEnv();
    final day = epochDayOf(DateTime(2025, 5, 1));
    await env.measurements.save(
      MeasurementEntry(day: day + 1, values: const {BodyMetric.bodyFat: 15.5}),
    );
    await env.measurements.save(
      MeasurementEntry(
        day: day,
        values: const {BodyMetric.bodyWeight: 80.25, BodyMetric.waist: 0.825},
        note: '-felt light, slept well',
      ),
    );
    final rows = parse(
      await env.container.read(backupServiceProvider).measurementsCsv(),
    );
    final header = rows.first.cast<String>();
    expect(
      [for (final r in rows.skip(1)) r.first],
      ['2025-05-01', '2025-05-02'],
    );
    expect(rows[1][header.indexOf('Body weight (kg)')], '80.25');
    expect(rows[1][header.indexOf('Waist (cm)')], '82.5');
    expect(rows[1].last, "'-felt light, slept well");
    expect(rows[2][header.indexOf('Body fat (%)')], '15.5');
  });

  test('empty data exports a header only', () async {
    final env = await createEnv();
    final backup = env.container.read(backupServiceProvider);
    expect(parse(await backup.workoutsCsv()), hasLength(1));
    expect(parse(await backup.measurementsCsv()), hasLength(1));
  });
}
