import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// "20 + 10 + 2.5", or a short text for an empty bar.
String platesText(PlateResult result) =>
    result.perSide.isEmpty
        ? 'Empty bar'
        : result.perSide.map(formatDecimal).join(' + ');

/// Shows the plates for [targetKg]. Returns the target in kilograms if the user
/// applies a new one.
Future<double?> showPlateSheet(BuildContext context, {double? targetKg}) =>
    showModalBottomSheet<double>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _PlateSheet(targetKg: targetKg),
    );

class _PlateSheet extends ConsumerStatefulWidget {
  const _PlateSheet({this.targetKg});

  final double? targetKg;

  @override
  ConsumerState<_PlateSheet> createState() => _PlateSheetState();
}

class _PlateSheetState extends ConsumerState<_PlateSheet> {
  late double? _targetKg = widget.targetKg;

  void _selectBar(WeightUnit unit, double bar) => ref
      .read(settingsProvider.notifier)
      .update(
        (s) => s.copyWith(
          calculators: s.calculators.withUnit(
            unit,
            s.calculators.forUnit(unit).copyWith(selectedBar: bar),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final unit = settings.weightUnit;
    final plates = settings.calculators.forUnit(unit);
    final tokens = context.tokens;
    final muted = context.textStyles.bodyMedium?.copyWith(
      color: tokens.textMuted,
    );
    final target = _targetKg;
    final result =
        target == null
            ? null
            : calculatePlates(
              target: weightToDisplay(target, unit),
              bar: plates.selectedBar,
              plates: plates.plates,
            );
    final counts = groupBy(result?.perSide ?? const <double>[], (p) => p);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Plate calculator',
                      style: context.textStyles.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push(Routes.settingsCalculators),
                    child: const Text('Edit plates'),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Target (${unit.label})',
                      style: context.textStyles.bodyLarge,
                    ),
                  ),
                  SizedBox(
                    width: 104,
                    child: MetricInputField(
                      field: SetField.weight,
                      canonicalValue: _targetKg,
                      placeholder: null,
                      textInputAction: TextInputAction.done,
                      onChanged:
                          (v) => setState(() => _targetKg = v?.toDouble()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Gap.m),
              SizedBox(
                height: 96,
                child: CustomPaint(
                  painter: BarPainter(
                    plates: result?.perSide ?? const [],
                    heaviest: plates.plates.maxOrNull ?? 1,
                    barColor: tokens.textMuted,
                    labelStyle: context.textStyles.labelMedium!.strong,
                    plateColors: [
                      (fill: tokens.accent, label: tokens.onAccent),
                      (fill: tokens.ink, label: tokens.onInk),
                      (fill: tokens.textMuted, label: tokens.surface),
                      (fill: tokens.chartIdle, label: tokens.text),
                    ],
                    order: [...plates.plates]..sort((a, b) => b.compareTo(a)),
                  ),
                ),
              ),
              const SizedBox(height: Gap.s),
              Text(
                counts.isEmpty
                    ? 'No plates'
                    : [
                      for (final MapEntry(:key, :value) in counts.entries)
                        '${value.length} × ${formatDecimal(key)}',
                    ].join('   '),
                textAlign: TextAlign.center,
                style: context.textStyles.titleMedium,
              ),
              Text('per side', textAlign: TextAlign.center, style: muted),
              if (result != null && !result.isExact) ...[
                const SizedBox(height: Gap.s),
                Text(
                  result.difference > 0
                      ? 'Closest load: ${formatDecimal(result.achieved)} '
                          '${unit.label}. '
                          '${formatDecimal(result.difference)} ${unit.label} '
                          'missing.'
                      : 'The bar alone is heavier than the target.',
                  textAlign: TextAlign.center,
                  style: context.textStyles.titleSmall,
                ),
              ],
              const SizedBox(height: Gap.l),
              FilterChipRow<double>(
                options: plates.bars,
                selected: plates.selectedBar,
                labelOf: (b) => '${formatDecimal(b)} ${unit.label} bar',
                onSelected: (b) => _selectBar(unit, b),
              ),
              const SizedBox(height: Gap.l),
              PrimaryButton(
                label: 'Use this weight',
                onPressed:
                    target == null
                        ? null
                        : () => Navigator.pop(context, target),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws one side of a loaded bar. Heavier plates are taller. Each plate shows
/// its weight if there is room, because the four colours repeat.
class BarPainter extends CustomPainter {
  BarPainter({
    required this.plates,
    required this.heaviest,
    required this.barColor,
    required this.labelStyle,
    required this.plateColors,
    required this.order,
  });

  final List<double> plates;
  final double heaviest;
  final Color barColor;
  final TextStyle labelStyle;
  final List<({Color fill, Color label})> plateColors;

  /// All available plates, heaviest first. It fixes the colour of each plate.
  final List<double> order;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final bar = Paint()..color = barColor;
    final sleeve = size.width * 0.3;
    canvas.drawRect(Rect.fromLTWH(0, middle - 3, sleeve, 6), bar);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(sleeve, middle - 12, 8, 24),
        const Radius.circular(2),
      ),
      bar,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(sleeve + 8, middle - 6, size.width - sleeve - 8, 12),
        const Radius.circular(3),
      ),
      bar,
    );
    if (plates.isEmpty) return;
    final room = size.width - sleeve - 24;
    final step = (room / plates.length).clamp(4.0, 32.0);
    var x = sleeve + 12;
    for (final plate in plates) {
      final height =
          size.height * (0.4 + 0.6 * (plate / heaviest).clamp(0.0, 1.0));
      final index = order.indexOf(plate).clamp(0, order.length);
      final colors = plateColors[index % plateColors.length];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, middle - height / 2, step - 2, height),
          const Radius.circular(4),
        ),
        Paint()..color = colors.fill,
      );
      if (step >= 28) {
        final label = TextPainter(
          text: TextSpan(
            text: formatDecimal(plate),
            style: labelStyle.copyWith(color: colors.label),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label
          ..paint(
            canvas,
            Offset(x + (step - 2 - label.width) / 2, middle - label.height / 2),
          )
          ..dispose();
      }
      x += step;
    }
  }

  @override
  bool shouldRepaint(BarPainter old) =>
      !const ListEquality<double>().equals(old.plates, plates) ||
      old.barColor != barColor ||
      old.heaviest != heaviest;
}
