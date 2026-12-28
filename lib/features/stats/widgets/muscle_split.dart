import 'dart:math';

import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';
import 'meter_row.dart';

/// The body map next to the most trained muscles.
class MuscleSplit extends StatelessWidget {
  const MuscleSplit({super.key, required this.sets, this.limit = 6});

  final Map<Muscle, double> sets;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final ranked = rankMuscles(sets);
    final most = ranked.isEmpty ? 1.0 : max(1.0, ranked.first.value);
    final more = ranked.length - limit;
    final map = BodyMap(intensity: BodyMap.scale(sets), compact: true);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ranked.isEmpty)
          Text(
            'No trained muscles in this period.',
            style: context.textStyles.bodySmall?.copyWith(
              color: context.tokens.textMuted,
            ),
          ),
        for (final MapEntry(key: muscle, value: count) in ranked.take(limit))
          MeterRow(
            label: muscle.label,
            fraction: count / most,
            value: formatDecimal(count, maxDecimals: 1),
            labelWidth: 78,
            valueWidth: 30,
          ),
        if (more > 0)
          Text(
            '+$more more',
            style: context.textStyles.bodySmall?.copyWith(
              color: context.tokens.textMuted,
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder:
          (context, box) =>
              box.maxWidth < scaledWidth(context, 270)
                  ? Column(children: [map, const SizedBox(height: Gap.m), list])
                  : Row(
                    // A long list pushes a centred map off the screen.
                    crossAxisAlignment:
                        limit > 6
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                    children: [
                      map,
                      const SizedBox(width: Gap.l),
                      Expanded(child: list),
                    ],
                  ),
    );
  }
}
