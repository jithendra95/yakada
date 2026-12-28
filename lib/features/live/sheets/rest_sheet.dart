import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// Picks a rest time to start now. Returns seconds, or null.
Future<int?> showStartRestSheet(BuildContext context, {required int usual}) {
  final options =
      {if (usual > 0) usual, 30, 60, 90, 120, 180, 300}.toList()..sort();
  return showModalBottomSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder:
        (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetTitle('Start a rest'),
                Wrap(
                  spacing: Gap.s,
                  runSpacing: Gap.s,
                  children: [
                    for (final seconds in options)
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context, seconds),
                        child: Text(formatDuration(seconds)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
  );
}
