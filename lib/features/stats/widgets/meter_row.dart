import 'package:flutter/material.dart';

import '../../../shared/shared.dart';

/// Widens a text column with the user's text size, up to half as wide again.
double scaledWidth(BuildContext context, double width) =>
    width * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1, 1.5);

/// One line of a ranked list: a name, a bar, and a figure.
class MeterRow extends StatelessWidget {
  const MeterRow({
    super.key,
    required this.label,
    required this.fraction,
    required this.value,
    this.labelWidth = 92,
    this.valueWidth = 40,
  });

  final String label;

  /// Length of the bar from 0 to 1.
  final double fraction;
  final String value;
  final double labelWidth;
  final double valueWidth;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          SizedBox(
            width: scaledWidth(context, labelWidth),
            child: Text(
              label,
              style: context.textStyles.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: Gap.s),
          Expanded(child: MeterBar(fraction)),
          const SizedBox(width: Gap.s),
          SizedBox(
            width: scaledWidth(context, valueWidth),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: context.textStyles.bodySmall?.strong,
            ),
          ),
        ],
      ),
    ),
  );
}

class MeterBar extends StatelessWidget {
  const MeterBar(this.fraction, {super.key, this.height = 6});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height / 2),
    child: Container(
      height: height,
      color: context.tokens.raised,
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: context.motion(Motion.values),
        curve: Motion.curve,
        alignment: Alignment.centerLeft,
        widthFactor: fraction.clamp(0, 1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.tokens.accent,
            borderRadius: BorderRadius.circular(height / 2),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}
