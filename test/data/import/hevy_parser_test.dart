import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/import/hevy_parser.dart';
import 'package:yakada/domain/domain.dart';

import '../../helpers/hevy_export.dart';

void main() {
  Matcher problem(String text) => throwsA(
    isA<ImportException>().having((e) => e.message, 'message', contains(text)),
  );

  test('groups rows into workouts, blocks, and sets', () {
    final file = parseRows([
      hevyRow(description: 'Felt good', kg: 60, reps: 8, type: 'warmup'),
      hevyRow(index: 1, kg: 100.5, reps: 5, rpe: 8.5, notes: 'Belt'),
      hevyRow(exercise: 'Plank', seconds: 75),
      hevyRow(index: 0, kg: 80, reps: 12, type: 'dropset'),
      hevyRow(title: 'Run', exercise: 'Running', km: 5.25, seconds: 1500),
    ]);
    expect(file.skipped, isEmpty);
    expect(file.warnings, isEmpty);
    expect(file.workouts.map((w) => w.title), ['Leg day', 'Run']);
    final legs = file.workouts.first;
    expect(legs.startedAt, DateTime(2025, 3, 28, 17, 29));
    expect(legs.durationS, 75 * 60);
    expect(legs.notes, 'Felt good');
    expect(legs.exercises.map((e) => (e.title, e.sets.length)), [
      ('Squat (Barbell)', 2),
      ('Plank', 1),
      ('Squat (Barbell)', 1),
    ]);
    final squat = legs.exercises.first;
    expect(squat.notes, 'Belt');
    expect(squat.sets.first.type, SetType.warmup);
    expect(squat.sets.last.values, const SetValues(weightKg: 100.5, reps: 5));
    expect(squat.sets.last.rpe, 8.5);
    expect(
      file.workouts.last.exercises.single.sets.single.values,
      const SetValues(distanceM: 5250, durationS: 1500),
    );
  });

  test('a restarted set number starts a second block', () {
    final file = parseRows([
      hevyRow(index: 0, reps: 5),
      hevyRow(index: 1, reps: 5),
      hevyRow(index: 0, reps: 8),
    ]);
    expect(file.workouts.single.exercises.map((e) => e.sets.length), [2, 1]);
  });

  test('numbers supersets per workout', () {
    final file = parseRows([
      hevyRow(exercise: 'A', superset: 7, reps: 5),
      hevyRow(exercise: 'B', superset: 7, reps: 5),
      hevyRow(exercise: 'C', reps: 5),
      hevyRow(exercise: 'D', superset: 0, reps: 5),
    ]);
    expect(file.workouts.single.exercises.map((e) => e.supersetGroup), [
      0,
      0,
      null,
      1,
    ]);
  });

  test('reads set types and falls back to normal', () {
    final file = parseRows([
      for (final (i, type)
          in ['normal', 'warmup', 'failure', 'dropset', '', 'myo'].indexed)
        hevyRow(index: i, type: type, reps: 5),
    ]);
    expect(file.workouts.single.exercises.single.sets.map((s) => s.type), [
      SetType.normal,
      SetType.warmup,
      SetType.failure,
      SetType.drop,
      SetType.normal,
      SetType.normal,
    ]);
    expect(file.warnings.single.rows, 1);
    expect(file.warnings.single.firstLine, 7);
  });

  test('converts pounds, miles, and metres', () {
    ImportFile parse(String weight, String distance) => parseHevyCsv(
      'exercise_title,start_time,$weight,$distance\n'
      'Sled,"28 Mar 2025, 17:29",100,2\n',
    );
    SetValues values(ImportFile f) =>
        f.workouts.single.exercises.single.sets.single.values;
    for (final name in ['weight_lbs', 'weight_lb']) {
      final file = parse(name, 'distance_miles');
      expect(values(file).weightKg, closeTo(45.359237, 1e-9));
      expect(values(file).distanceM, closeTo(3218.688, 1e-9));
      expect(file.weightUnit, WeightUnit.lb);
      expect(file.distanceUnit, DistanceUnit.mi);
    }
    expect(values(parse('weight_kg', 'distance_meters')).distanceM, 2);
  });

  test('accepts any column order, missing columns, and decimal commas', () {
    final file = parseHevyCsv(
      '\u{FEFF}Reps;Weight_KG;Exercise_Title;extra;Start_Time\r\n'
      '5;62,5;Squat;x;28 Mar 2025, 17:29\r\n'
      ';;;;\r\n',
    );
    final workout = file.workouts.single;
    expect(workout.title, 'Workout');
    expect(workout.durationS, 0);
    expect(
      workout.exercises.single.sets.single.values,
      const SetValues(weightKg: 62.5, reps: 5),
    );
    expect(file.skipped, isEmpty);
  });

  test('counts bad rows with a reason and keeps the rest', () {
    final file = parseRows([
      hevyRow(start: 'soon', reps: 5),
      hevyRow(exercise: ' ', reps: 5),
      hevyRow(kg: 'heavy', reps: 5),
      hevyRow(kg: -5, reps: 5),
      hevyRow(reps: 5.5),
      hevyRow(kg: 0, reps: 0),
      '${hevyRow(reps: 5)},8',
      hevyRow(reps: 5),
    ]);
    expect(file.workouts.single.setCount, 1);
    expect(file.skipped.map((i) => (i.rows, i.firstLine)), [
      (1, 2),
      (1, 3),
      (3, 4),
      (1, 7),
      (1, 8),
    ]);
    expect(
      file.skipped.map((i) => i.reason),
      contains('A number is not readable'),
    );
  });

  test('a bad end time or RPE keeps the set', () {
    final file = parseRows([
      hevyRow(end: '27 Mar 2025, 17:29', reps: 5, rpe: 11),
      hevyRow(index: 1, end: '27 Mar 2025, 17:29', reps: 5),
    ]);
    expect(file.workouts.single.setCount, 2);
    expect(file.workouts.single.durationS, 0);
    expect(file.warnings.map((i) => i.rows), [1, 1]);
  });

  test('open numeric dates are left out, never guessed', () {
    final open = hevyRow(start: '03/04/2025 10:00', end: '', reps: 5);
    final file = parseRows([open]);
    expect(file.workouts, isEmpty);
    expect(file.skipped.single.reason, contains('day/month'));

    final decided = parseRows([
      open,
      hevyRow(start: '28/04/2025 10:00', end: '', reps: 5),
    ]);
    expect(decided.workouts.first.startedAt, DateTime(2025, 4, 3, 10));
  });

  test('explains a wrong file', () {
    expect(() => parseHevyCsv(''), problem('empty'));
    expect(
      () => parseHevyCsv('date,weight_kg\n2025-01-01,80'),
      problem('not a Hevy workout export'),
    );
    expect(
      () => parseHevyCsv('start_time,exercise_title\nx,y'),
      problem('no columns for set values'),
    );
    expect(
      () => parseHevyCsv('$hevyHeader\n"Leg day'),
      problem('damaged or incomplete'),
    );
  });

  test('workout IDs are stable across versions of the app', () {
    // Changed IDs would import every workout a second time.
    expect(
      hevyWorkoutId(DateTime(2025, 3, 28, 17, 29, 45), 'a'),
      'hevy_202503281729_${stableHash('a')}',
    );
    expect(stableHash(''), 'cbf29ce484222325');
    expect(stableHash('a'), isNot(stableHash('b')));
    expect(stableHash('Leg day'), '5b1e33bb5ed9660f');
  });
}
