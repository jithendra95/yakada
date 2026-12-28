import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/exercises/application/exercise_providers.dart';
import 'package:yakada/features/exercises/application/exercise_search.dart';
import 'package:yakada/features/exercises/application/metric_axis.dart';
import 'package:yakada/shared/format/formatters.dart';

import '../../helpers/fixtures.dart';

void main() {
  final index = ExerciseIndex(fixtureExercises);
  List<Exercise> find(String query) => index.search(query: query);

  group('search', () {
    test('ignores case, punctuation, word order, and spacing', () {
      expect(find('BARBELL press'), [bench]);
      expect(find('push-up'), [pushUp]);
      expect(find('pushup'), [pushUp]);
      expect(find('push ups'), [pushUp]);
      expect(find('  '), fixtureExercises);
    });

    test('matches equipment and primary muscle', () {
      expect(find('cardio'), contains(running));
      expect(find('machine'), [assistedDip]);
    });

    test('matches word starts only, so "lat" skips "plate"', () {
      expect(find('lat'), [pullUp, weightedPullUp]);
    });

    test('names that start with the query rank first', () {
      final result = ExerciseIndex([
        bench.copyWith(id: '1', name: 'Incline Press'),
        bench.copyWith(id: '2', name: 'Press Around'),
      ]).search(query: 'press');
      expect([for (final e in result) e.id], ['2', '1']);
    });

    test('filters combine, and secondary muscles rank last', () {
      expect(index.search(equipment: Equipment.barbell), [bench, squat]);
      expect(
        index.search(muscle: Muscle.triceps),
        // Triceps is secondary for the bench press.
        [assistedDip, bench],
      );
      expect(
        index.search(
          query: 'squat',
          equipment: Equipment.barbell,
          muscle: Muscle.chest,
        ),
        isEmpty,
      );
    });

    test('a keystroke over the whole library takes well under a frame', () {
      final seed =
          (jsonDecode(File('assets/data/exercises.json').readAsStringSync())
                  as Map)['exercises']
              as List;
      final all = ExerciseIndex([
        for (final (i, e) in seed.indexed)
          bench.copyWith(id: '$i', name: (e as Map)['name'] as String),
      ]);
      all.search(query: 'warm up');
      final watch = Stopwatch()..start();
      for (var i = 0; i < 100; i++) {
        all.search(query: 'dumbbell press');
      }
      // An average of 8 ms, in debug mode and on a busy machine.
      expect(watch.elapsedMilliseconds, lessThan(800));
    });
  });

  test('chart ranges start on the same day of an earlier month', () {
    final today = DateTime(2025, 2, 10, 23);
    int days(ChartRange r) =>
        DateTime.utc(2025, 2, 10).millisecondsSinceEpoch ~/ 86400000 -
        r.firstDay(today)!;
    expect(days(ChartRange.threeMonths), 92);
    expect(days(ChartRange.year), 366);
    expect(ChartRange.all.firstDay(today), isNull);
  });

  group('metric axis', () {
    const imperial = Formatters(
      weightUnit: WeightUnit.lb,
      distanceUnit: DistanceUnit.mi,
    );
    MetricAxis axis(ExerciseMetric m, [List<double> v = const []]) =>
        MetricAxis.of(m, imperial, v);

    test('converts points to display units', () {
      final a = axis(ExerciseMetric.heaviestWeight);
      expect(a.convert(100 * 0.45359237), closeTo(100, 1e-9));
      expect(a.format(100), '100');
      expect(a.formatFull(1234.5), '1,234.5 lb');
    });

    test('uses short units only if every distance is short', () {
      const m = ExerciseMetric.longestDistance;
      expect(axis(m, [20, 30]).formatFull(30), '30 yd');
      expect(axis(m, [20, 3000]).formatFull(2), '2 mi');
    });

    test('pace is per display unit', () {
      final a = axis(ExerciseMetric.bestPace);
      expect(a.formatFull(a.convert(300)), '8:03 /mi');
    });
  });
}
