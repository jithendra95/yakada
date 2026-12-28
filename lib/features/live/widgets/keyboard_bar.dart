import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';
import '../sheets/plate_sheet.dart';
import 'live_scope.dart';

/// Sits above the keyboard while an input has the focus. Number pads on iOS
/// have no action key, so the bar offers Next and a way to close the keyboard.
class KeyboardBar extends ConsumerWidget {
  const KeyboardBar({super.key, required this.focused});

  final InputKey focused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final (isBarbell, targetKg) = ref.watch(
      liveWorkoutProvider.select((s) {
        final live = s.valueOrNull;
        final equipment =
            live?.exerciseOfSet(focused.setId)?.exercise.equipment;
        return (
          equipment == Equipment.barbell && focused.field == SetField.weight,
          live?.effectiveValues(focused.setId).weightKg,
        );
      }),
    );
    return Material(
      color: tokens.bar,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: tokens.outline)),
        ),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child:
                    isBarbell
                        ? _PlateButton(targetKg: targetKg, setId: focused.setId)
                        : const SizedBox.shrink(),
              ),
              IconButton(
                tooltip: 'Close keyboard',
                icon: const Icon(Icons.keyboard_hide_outlined),
                color: tokens.textMuted,
                onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
                onPressed: () => LiveScope.of(context).focusNext(focused),
                child: const Text('Next'),
              ),
              const SizedBox(width: Gap.xs),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlateButton extends ConsumerWidget {
  const _PlateButton({required this.setId, required this.targetKg});

  final String setId;
  final double? targetKg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final (unit, plates) = ref.watch(
      settingsProvider.select(
        (s) => (s.weightUnit, s.calculators.forUnit(s.weightUnit)),
      ),
    );
    final target = targetKg;
    var text = 'Plate calculator';
    if (target != null) {
      final result = calculatePlates(
        target: weightToDisplay(target, unit),
        bar: plates.selectedBar,
        plates: plates.plates,
      );
      text = platesText(result);
      if (result.difference < 0) text = 'Lighter than the bar';
      if (result.difference > 0) {
        text += ' (${formatDecimal(result.difference)} ${unit.label} short)';
      }
    }
    return InkWell(
      onTap: () async {
        // The sheet takes the focus, which removes this bar and its ref.
        final controller = ref.read(liveWorkoutProvider.notifier);
        final kg = await showPlateSheet(context, targetKg: target);
        if (kg != null) controller.setValue(setId, SetField.weight, kg);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.l),
        child: Row(
          children: [
            Icon(Icons.fitness_center, size: 18, color: tokens.text),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.labelLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
