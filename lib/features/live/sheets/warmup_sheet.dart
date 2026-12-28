import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_state.dart';
import '../application/live_workout_controller.dart';
import 'stepper_field.dart';

/// The weight of the first normal set, typed or from its placeholder.
double? workingWeightKg(LiveState live, String exerciseId) {
  final first = live
      .setsOf(exerciseId)
      .firstWhereOrNull((s) => s.type == SetType.normal);
  return first == null ? null : live.effectiveValues(first.id).weightKg;
}

/// Warm-up sets in kilograms for a working weight in kilograms. Rounds in the
/// user's unit.
List<SetValues> warmupValues({
  required double workingKg,
  required List<WarmupStep> scheme,
  required Equipment equipment,
  required WeightUnit unit,
  required CalculatorSettings calculators,
}) {
  final plates = calculators.forUnit(unit);
  final isBarbell = equipment == Equipment.barbell;
  return [
    for (final step in buildWarmup(
      working: weightToDisplay(workingKg, unit),
      scheme: scheme,
      roundingStep:
          equipment == Equipment.dumbbell
              ? plates.dumbbellStep
              : plates.barbellStep,
      minimum: isBarbell ? plates.selectedBar : 0,
    ))
      SetValues(
        weightKg: weightFromDisplay(step.weight, unit),
        reps: step.reps,
      ),
  ];
}

/// Previews warm-up sets. Returns the sets to insert, or null.
Future<List<SetValues>?> showWarmupSheet(
  BuildContext context,
  String exerciseId,
) => showModalBottomSheet<List<SetValues>>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _WarmupSheet(exerciseId: exerciseId),
);

class _WarmupSheet extends ConsumerStatefulWidget {
  const _WarmupSheet({required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<_WarmupSheet> createState() => _WarmupSheetState();
}

class _WarmupSheetState extends ConsumerState<_WarmupSheet> {
  late List<WarmupStep> _scheme = [
    ...ref.read(settingsProvider).calculators.warmupScheme,
  ];
  late double? _working = switch (ref.read(liveWorkoutProvider).valueOrNull) {
    null => null,
    final live => workingWeightKg(live, widget.exerciseId),
  };

  void _change(int index, WarmupStep step) => setState(
    () =>
        _scheme = [for (final (i, s) in _scheme.indexed) i == index ? step : s],
  );

  @override
  Widget build(BuildContext context) {
    final item = ref.watch(liveExerciseProvider(widget.exerciseId));
    if (item == null) return const SizedBox.shrink();
    final settings = ref.watch(settingsProvider);
    final format = ref.watch(formattersProvider);
    final tokens = context.tokens;
    final working = _working;
    final values =
        working == null || working <= 0
            ? const <SetValues>[]
            : warmupValues(
              workingKg: working,
              scheme: _scheme,
              equipment: item.exercise.equipment,
              unit: settings.weightUnit,
              calculators: settings.calculators,
            );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetTitle('Warm-up sets'),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Working weight (${format.weightUnit.label})',
                      style: context.textStyles.bodyLarge,
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: MetricInputField(
                      field: SetField.weight,
                      canonicalValue: _working,
                      placeholder: null,
                      textInputAction: TextInputAction.done,
                      onChanged:
                          (v) => setState(() => _working = v?.toDouble()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              for (final (i, step) in _scheme.indexed)
                Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text(
                        values.isEmpty
                            ? '–'
                            : format.weight(values[i].weightKg!),
                        style: context.textStyles.titleSmall,
                      ),
                    ),
                    Expanded(
                      child: StepperField(
                        label: 'percentage',
                        text: '${formatDecimal(step.percent)}%',
                        onStep:
                            (d) => _change(
                              i,
                              step.copyWith(
                                percent:
                                    (step.percent + d * 5)
                                        .clamp(5, 100)
                                        .toDouble(),
                              ),
                            ),
                      ),
                    ),
                    Expanded(
                      child: StepperField(
                        label: 'reps',
                        text: '× ${step.reps}',
                        onStep:
                            (d) => _change(
                              i,
                              step.copyWith(reps: max(1, step.reps + d)),
                            ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove set',
                      icon: Icon(
                        Icons.close,
                        size: 20,
                        color: tokens.textMuted,
                      ),
                      onPressed:
                          () => setState(
                            () => _scheme = [..._scheme]..removeAt(i),
                          ),
                    ),
                  ],
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed:
                      () => setState(
                        () =>
                            _scheme = [
                              ..._scheme,
                              _scheme.lastOrNull ??
                                  const WarmupStep(percent: 50, reps: 5),
                            ],
                      ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add set'),
                ),
              ),
              if (values.isEmpty && _scheme.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Text(
                    'Enter a working weight to see the sets.',
                    style: context.textStyles.bodyMedium?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
                ),
              const SizedBox(height: Gap.s),
              PrimaryButton(
                label: switch (values.length) {
                  1 => 'Insert 1 set',
                  0 => 'Insert sets',
                  final n => 'Insert $n sets',
                },
                onPressed:
                    values.isEmpty
                        ? null
                        : () => Navigator.pop(context, values),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
