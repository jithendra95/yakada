import 'package:flutter/material.dart';

import '../../../shared/shared.dart';

/// A text field with its label above the box.
class LabelledField extends StatelessWidget {
  const LabelledField({
    super.key,
    required this.label,
    required this.controller,
    this.icon,
    this.hint,
    this.style,
    this.minLines = 1,
    this.maxLines = 1,
    this.autofocus = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final IconData? icon;
  final String? hint;
  final TextStyle? style;
  final int minLines;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = context.tokens.textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: muted),
                const SizedBox(width: Gap.xs),
              ],
              Text(
                label,
                style: context.textStyles.labelMedium?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            minLines: minLines,
            maxLines: maxLines,
            style: style,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: hint),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
