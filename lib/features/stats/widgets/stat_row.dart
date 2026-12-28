import 'package:flutter/material.dart';

import '../../../shared/shared.dart';

/// Headline figures in one line. Longer figures get more room, so a large
/// volume does not shrink next to a short count.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key});

  final List<(String label, String value)> stats;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, (label, value)) in stats.indexed)
        Expanded(
          flex: (label.length > value.length ? label : value).length.clamp(
            6,
            12,
          ),
          child: Padding(
            padding: EdgeInsets.only(right: i == stats.length - 1 ? 0 : Gap.m),
            child: StatTile(label: label, value: value),
          ),
        ),
    ],
  );
}
