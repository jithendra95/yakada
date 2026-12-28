class PlateResult {
  const PlateResult({
    required this.perSide,
    required this.achieved,
    required this.difference,
  });

  /// Plates for one side, heaviest first.
  final List<double> perSide;

  /// Bar plus plates on both sides.
  final double achieved;

  /// Target minus [achieved]. Negative when the target is below the bar.
  final double difference;

  bool get isExact => difference == 0;
}

int _milli(double v) => (v * 1000).round();

/// Loads a bar greedily with an unlimited supply of [plates]. All values share
/// one display unit. Integer thousandths avoid floating-point drift.
PlateResult calculatePlates({
  required double target,
  required double bar,
  required List<double> plates,
}) {
  final targetM = _milli(target);
  final barM = _milli(bar);
  final sizes =
      plates.map(_milli).where((p) => p > 0).toSet().toList()
        ..sort((a, b) => b.compareTo(a));

  var remaining = targetM - barM;
  final perSide = <double>[];
  for (final size in sizes) {
    while (remaining >= size * 2) {
      perSide.add(size / 1000);
      remaining -= size * 2;
    }
  }
  return PlateResult(
    perSide: perSide,
    achieved: (targetM - remaining) / 1000,
    difference: remaining / 1000,
  );
}
