import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Numbers normal sets from 1. Special sets show their letter.
List<String> setMarks(Iterable<SetType> types) {
  var number = 0;
  return [for (final type in types) type.mark ?? '${++number}'];
}

/// A compact read-only row for one set, or for several equal sets.
class SetLine extends StatelessWidget {
  const SetLine({
    super.key,
    required this.type,
    required this.mark,
    required this.text,
    this.trailing,
  });

  final SetType type;

  /// Null leaves the column out.
  final String? mark;
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${type.label}: $text',
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          if (mark case final mark?)
            ExcludeSemantics(
              child: SizedBox(
                width: 28,
                child: Text(
                  mark,
                  style: context.textStyles.labelLarge?.copyWith(
                    color:
                        type == SetType.normal
                            ? context.tokens.textMuted
                            : context.tokens.setTypeColor(type),
                  ),
                ),
              ),
            ),
          Expanded(
            child: ExcludeSemantics(
              child: Text(text, style: context.textStyles.bodyMedium),
            ),
          ),
          if (trailing case final trailing?) trailing,
        ],
      ),
    ),
  );
}
