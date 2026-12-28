import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Numbers the superset groups by first appearance: 0 becomes "Superset A".
Map<int, int> supersetNumbers(List<WorkoutExercise> exercises) {
  final numbers = <int, int>{};
  for (final group in exercises.map((e) => e.supersetGroup).nonNulls) {
    numbers.putIfAbsent(group, () => numbers.length);
  }
  return numbers;
}

class SupersetLabel extends StatelessWidget {
  const SupersetLabel(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.link, size: 14, color: context.tokens.supersetColor(number)),
      const SizedBox(width: Gap.xs),
      Flexible(
        child: Text(
          'Superset ${String.fromCharCode(65 + number % 26)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textStyles.labelMedium,
        ),
      ),
    ],
  );
}
