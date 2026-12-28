import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';
import 'meter_row.dart';

/// The share of each region and its change in percentage points.
class ShareTable extends StatelessWidget {
  const ShareTable({super.key, required this.current, this.previous});

  final Map<MuscleGroup, double> current;

  /// Null, or all zero, hides the change column.
  final Map<MuscleGroup, double>? previous;

  @override
  Widget build(BuildContext context) {
    final before = previous;
    final canCompare = before != null && before.values.any((v) => v > 0);
    final longest = current.values.fold(0.01, max);
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    return Column(
      children: [
        for (final group in MuscleGroup.values)
          Row(
            children: [
              Expanded(
                child: MeterRow(
                  label: group.label,
                  fraction: (current[group] ?? 0) / longest,
                  value: '${((current[group] ?? 0) * 100).round()}%',
                  labelWidth: 72,
                ),
              ),
              if (canCompare)
                SizedBox(
                  width: scaledWidth(context, 44),
                  child: Text(
                    _change((current[group] ?? 0) - (before[group] ?? 0)),
                    textAlign: TextAlign.right,
                    style: muted,
                  ),
                ),
            ],
          ),
        if (canCompare)
          Padding(
            padding: const EdgeInsets.only(top: Gap.xs),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('Change in percentage points', style: muted),
            ),
          ),
      ],
    );
  }

  static String _change(double difference) {
    final points = (difference * 100).round();
    return points == 0 ? '±0' : '${points > 0 ? '+' : '−'}${points.abs()}';
  }
}
