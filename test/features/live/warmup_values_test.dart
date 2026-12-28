import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/sheets/warmup_sheet.dart';

void main() {
  List<double> weights(
    double display,
    Equipment equipment, [
    WeightUnit unit = WeightUnit.kg,
  ]) => [
    for (final v in warmupValues(
      workingKg: weightFromDisplay(display, unit),
      scheme: defaultWarmupScheme,
      equipment: equipment,
      unit: unit,
      calculators: const CalculatorSettings(),
    ))
      double.parse(weightToDisplay(v.weightKg!, unit).toStringAsFixed(6)),
  ];

  test('barbells round to 2.5 kg and never go below the bar', () {
    expect(weights(102.5, Equipment.barbell), [40, 62.5, 82.5]);
    expect(weights(30, Equipment.barbell), [20, 20, 25]);
  });

  test('dumbbells use their own step and no minimum', () {
    expect(weights(22, Equipment.dumbbell), [8, 14, 18]);
  });

  test('pounds round in pounds', () {
    expect(weights(225, Equipment.barbell, WeightUnit.lb), [90, 135, 180]);
  });
}
