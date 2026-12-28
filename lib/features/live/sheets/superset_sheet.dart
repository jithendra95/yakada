import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';

/// Picks the partner for [exerciseId]. Returns its workout exercise ID.
Future<String?> showSupersetSheet(BuildContext context, String exerciseId) =>
    showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _SupersetSheet(exerciseId: exerciseId),
    );

class _SupersetSheet extends ConsumerWidget {
  const _SupersetSheet({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveWorkoutProvider).valueOrNull;
    final self = live?.exercises[exerciseId];
    if (live == null || self == null) return const SizedBox.shrink();
    final options = [
      for (final id in live.exerciseOrder)
        if (live.exercises[id] case final e?
            when id != exerciseId &&
                (e.supersetGroup == null ||
                    e.supersetGroup != self.supersetGroup))
          e,
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
              child: Text(
                'Superset with ${self.exercise.name}',
                style: context.textStyles.titleLarge,
              ),
            ),
            if (options.isEmpty)
              const Padding(
                padding: EdgeInsets.all(Gap.l),
                child: Text('Every exercise is already in this superset.'),
              ),
            for (final e in options)
              ExerciseTile(
                exercise: e.exercise,
                subtitle: switch (live.supersetLabel(e.id)) {
                  null => null,
                  final label => 'In superset $label',
                },
                onTap: () => Navigator.pop(context, e.id),
              ),
          ],
        ),
      ),
    );
  }
}
