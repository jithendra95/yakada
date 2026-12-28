import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/application/today.dart';
import '../application/routine_text.dart';
import 'routine_actions.dart';

class RoutineCard extends ConsumerWidget {
  const RoutineCard({super.key, required this.summary});

  final RoutineSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final routine = summary.routine;
    final names = summary.exerciseNames;
    final muted = context.textStyles.bodySmall?.copyWith(color: t.textMuted);
    final last = summary.lastPerformed;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.xs, Gap.s),
      onTap: () => context.push(Routes.routine(routine.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  routine.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Options for ${routine.name}',
                color: t.textMuted,
                icon: const Icon(Icons.more_horiz),
                onPressed: () => showRoutineMenu(context, ref, routine),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: Gap.m),
            child: Text(
              names.isEmpty ? 'No exercises' : names.join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
          const SizedBox(height: Gap.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    if (names.length == 1)
                      '1 exercise'
                    else
                      '${names.length} exercises',
                    if (last != null)
                      relativeDay(
                        last,
                        ref.watch(todayProvider),
                        ref.watch(formattersProvider),
                      ),
                  ].join(' · '),
                  style: muted,
                ),
              ),
              // Quiet, because the page repeats it for each routine.
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.raised,
                  foregroundColor: t.text,
                ),
                onPressed:
                    () =>
                        WorkoutLauncher.startRoutine(context, ref, routine.id),
                child: Text('Start', semanticsLabel: 'Start ${routine.name}'),
              ),
              const SizedBox(width: Gap.m),
            ],
          ),
        ],
      ),
    );
  }
}
