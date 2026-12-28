import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/shared.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  const metric = Formatters();
  const imperial = Formatters(
    weightUnit: WeightUnit.lb,
    distanceUnit: DistanceUnit.mi,
    lengthUnit: LengthUnit.inch,
  );

  test('weights, volumes, and lengths follow the units', () {
    expect(metric.weight(62.5), '62.5 kg');
    expect(imperial.weight(weightFromDisplay(135, WeightUnit.lb)), '135 lb');
    expect(metric.volume(12340.4), '12,340 kg');
    expect(metric.length(0.385), '38.5 cm');
    expect(imperial.length(0.254), '10 in');
    expect(metric.bodyMetric(BodyMetric.bodyFat, 15.25), '15.3%');
  });

  test('distances switch to a short unit', () {
    expect(metric.distance(5200), '5.2 km');
    expect(metric.distance(20, short: true), '20 m');
    expect(imperial.distance(0.9144 * 20, short: true), '20 yd');
    expect(metric.record(RecordKind.longestDistance, 400), '400 m');
    expect(metric.record(RecordKind.longestDistance, 5000), '5 km');
  });

  test('durations, pace, and dates', () {
    expect(metric.durationLong(3900), '1 h 5 min');
    expect(metric.durationLong(7200), '2 h');
    expect(metric.durationLong(300), '5 min');
    expect(metric.pace(300), '5:00 /km');
    expect(imperial.pace(300), '8:03 /mi');
    expect(metric.dateTime(DateTime(2025, 6, 2, 18, 5)), '2 Jun 2025, 18:05');
  });

  test('set lines cover every type', () {
    const v = SetValues(weightKg: 20, reps: 5, durationS: 90, distanceM: 1000);
    expect(
      {for (final t in ExerciseType.values) t: metric.setLine(t, v)},
      {
        ExerciseType.weightReps: '20 kg × 5',
        ExerciseType.bodyweightReps: '5 reps',
        ExerciseType.weightedBodyweight: '+20 kg × 5',
        ExerciseType.assistedBodyweight: '−20 kg × 5',
        ExerciseType.duration: '1:30',
        ExerciseType.durationWeight: '20 kg × 1:30',
        ExerciseType.distanceDuration: '1 km in 1:30',
        ExerciseType.weightDistance: '20 kg × 1000 m',
      },
    );
    expect(metric.setLine(ExerciseType.weightReps, const SetValues()), '– × –');
  });

  test('rep targets', () {
    expect(
      metric.repTarget(const SetTargets(repsMin: 8, repsMax: 12)),
      '8–12 reps',
    );
    expect(
      metric.repTarget(const SetTargets(repsMin: 8, repsMax: 8)),
      '8 reps',
    );
    expect(metric.repTarget(const SetTargets()), isNull);
  });

  test('chart scales use round steps', () {
    expect(niceScale(0, 100), (min: 0.0, max: 100.0, step: 25.0));
    final s = niceScale(82, 97);
    expect(s.min, lessThanOrEqualTo(82));
    expect(s.max, greaterThanOrEqualTo(97));
    expect(s.step, 5);
    final flat = niceScale(60, 60);
    expect(flat.min, lessThan(60));
    expect(flat.max, greaterThan(60));
  });

  for (final (name, t) in [
    ('dark', AppTokens.dark),
    ('light', AppTokens.light),
  ]) {
    test('$name text colours reach a contrast of 4.5', () {
      final pairs = {
        'accent button': (t.onAccent, t.accent),
        'ink button': (t.onInk, t.ink),
        'muted on hero': (AppTokens.dark.textMuted, t.hero),
        'red on hero': (AppTokens.dark.accentText, t.hero),
        for (final (surfaceName, surface) in [
          ('background', t.background),
          ('surface', t.surface),
          ('raised', t.raised),
          ('setComplete', t.setComplete),
        ])
          for (final (colorName, color) in [
            ('text', t.text),
            ('muted', t.textMuted),
            ('red', t.accentText),
          ])
            '$colorName on $surfaceName': (color, surface),
        'text on recordTint': (t.text, t.recordTint),
        'muted on recordTint': (t.textMuted, t.recordTint),
        for (var rpe = 6.0; rpe <= 10; rpe += 0.5)
          'rpe $rpe': (t.rpeColor(rpe), t.raised),
      };
      final low = {
        for (final MapEntry(:key, value: (a, b)) in pairs.entries)
          if (_contrast(a, b) < 4.5) key: _contrast(a, b).toStringAsFixed(2),
      };
      expect(low, isEmpty);
    });

    test('$name record medals reach a contrast of 3', () {
      final low = {
        for (final (key, a, b) in [
          ('background', t.record, t.background),
          ('surface', t.record, t.surface),
          ('raised', t.record, t.raised),
          ('setComplete', t.record, t.setComplete),
          ('recordTint', t.record, t.recordTint),
          ('onRecord', t.onRecord, t.record),
        ])
          if (_contrast(a, b) < 3) key: _contrast(a, b).toStringAsFixed(2),
      };
      expect(low, isEmpty);
    });
  }
}
