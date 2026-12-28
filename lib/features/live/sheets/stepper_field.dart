import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../shared/shared.dart';

/// A value between a minus and a plus button.
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.text,
    required this.onStep,
  });

  /// Names the value for screen readers.
  final String label;
  final String text;

  /// Receives -1 or 1.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String action, int step) => InkResponse(
      radius: 20,
      onTap: () {
        Haptics.selection();
        onStep(step);
      },
      child: SizedBox(
        width: 34,
        height: minTouchTarget,
        child: Icon(
          icon,
          size: 18,
          color: context.tokens.textMuted,
          semanticLabel: '$action $label',
        ),
      ),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        button(Icons.remove, 'Decrease', -1),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: context.textStyles.titleSmall),
          ),
        ),
        button(Icons.add, 'Increase', 1),
      ],
    );
  }
}
