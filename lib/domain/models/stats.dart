class ChartPoint {
  const ChartPoint({required this.date, required this.value, this.workoutId});

  final DateTime date;
  final double value;
  final String? workoutId;

  @override
  bool operator ==(Object other) =>
      other is ChartPoint &&
      other.date == date &&
      other.value == value &&
      other.workoutId == workoutId;

  @override
  int get hashCode => Object.hash(date, value, workoutId);

  @override
  String toString() => 'ChartPoint($date, $value)';
}

class PeriodTotals {
  const PeriodTotals({
    this.workouts = 0,
    this.durationS = 0,
    this.volumeKg = 0,
    this.sets = 0,
    this.reps = 0,
    this.records = 0,
  });

  final int workouts;
  final int durationS;
  final double volumeKg;
  final int sets;
  final int reps;
  final int records;

  @override
  bool operator ==(Object other) =>
      other is PeriodTotals &&
      other.workouts == workouts &&
      other.durationS == durationS &&
      other.volumeKg == volumeKg &&
      other.sets == sets &&
      other.reps == reps &&
      other.records == records;

  @override
  int get hashCode =>
      Object.hash(workouts, durationS, volumeKg, sets, reps, records);
}
