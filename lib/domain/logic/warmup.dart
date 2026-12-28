import 'dart:math';

class WarmupStep {
  const WarmupStep({required this.percent, required this.reps});

  /// Share of the working weight, from 0 to 100.
  final double percent;
  final int reps;

  WarmupStep copyWith({double? percent, int? reps}) =>
      WarmupStep(percent: percent ?? this.percent, reps: reps ?? this.reps);

  @override
  bool operator ==(Object other) =>
      other is WarmupStep && other.percent == percent && other.reps == reps;

  @override
  int get hashCode => Object.hash(percent, reps);
}

const defaultWarmupScheme = [
  WarmupStep(percent: 40, reps: 5),
  WarmupStep(percent: 60, reps: 5),
  WarmupStep(percent: 80, reps: 3),
];

/// Builds warm-up sets in display units. Each weight rounds to the nearest
/// [roundingStep] and never drops below [minimum] (the bar for barbells).
List<({double weight, int reps})> buildWarmup({
  required double working,
  required List<WarmupStep> scheme,
  required double roundingStep,
  double minimum = 0,
}) {
  double round(double v) {
    if (roundingStep <= 0) return v;
    final rounded = (v / roundingStep).round() * roundingStep;
    return (rounded * 1000).round() / 1000;
  }

  return [
    for (final step in scheme)
      (
        weight: max(minimum, round(working * step.percent / 100)),
        reps: step.reps,
      ),
  ];
}
