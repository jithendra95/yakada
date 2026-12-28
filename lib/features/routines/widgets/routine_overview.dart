import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/widgets/set_lines.dart';
import '../application/routine_estimate.dart';
import '../application/routine_text.dart';

/// "About 55 min"
String estimateText(WidgetRef ref, List<RoutineExercise> exercises) {
  final seconds = estimateRoutineSeconds(
    exercises,
    defaultRest: ref.watch(
      settingsProvider.select((s) => s.defaultRestSeconds),
    ),
  );
  // Five-minute steps show that this is a guess.
  final rounded = (seconds / 300).ceil() * 300;
  return ref.watch(formattersProvider).durationLong(rounded);
}

/// Notes, key figures, and all exercises with their targets. The routine
/// detail and the template preview share it.
class RoutineOverview extends ConsumerWidget {
  const RoutineOverview({
    super.key,
    required this.detail,
    this.lastPerformed,
    this.chart,
  });

  final RoutineDetail detail;

  /// Null leaves the figure out, which fits templates.
  final String? lastPerformed;
  final Widget? chart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises = detail.exercises;
    final notes = detail.routine.notes;
    final letters = supersetLetters(exercises.map((e) => e.supersetGroup));
    final sets = exercises.fold(0, (sum, e) => sum + e.sets.length);
    final stats = [
      ('Exercises', '${exercises.length}'),
      ('Sets', '$sets'),
      ('Duration', '~${estimateText(ref, exercises)}'),
      if (lastPerformed case final last?) ('Last done', last),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (notes != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.m),
                  child: Text(
                    notes,
                    style: context.textStyles.bodyMedium?.copyWith(
                      color: context.tokens.textMuted,
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, (label, value)) in stats.indexed) ...[
                    if (i > 0) const SizedBox(width: Gap.s),
                    Expanded(
                      flex: i < 2 ? 3 : 4,
                      child: StatTile(label: label, value: value),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        if (chart case final chart?) ...[chart, const SizedBox(height: Gap.s)],
        if (exercises.isEmpty)
          const EmptyState(
            icon: Icons.fitness_center,
            title: 'No exercises',
            message: 'Edit the routine to add some.',
          ),
        for (final e in exercises)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: _ExerciseCard(
              item: e,
              supersetLetter: letters[e.supersetGroup],
            ),
          ),
      ],
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({required this.item, required this.supersetLetter});

  final RoutineExercise item;
  final String? supersetLetter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final format = ref.watch(formattersProvider);
    final rest = resolveRest(
      workoutExercise: item.restSeconds,
      exercise: item.exercise.restSeconds,
      fallback: ref.watch(settingsProvider.select((s) => s.defaultRestSeconds)),
    );
    final groups = groupSets(item.sets);
    final hasMarks = groups.any((g) => g.type.mark != null);
    return SupersetFrame(
      group: item.supersetGroup,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
        onTap: () => context.push(Routes.exercise(item.exercise.id)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExerciseThumbnail(item.exercise, size: 40),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.exercise.name,
                    style: context.textStyles.titleMedium,
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (supersetLetter != null)
                          TextSpan(
                            text: 'Superset $supersetLetter · ',
                            style: TextStyle(
                              color: t.supersetColor(item.supersetGroup!),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        TextSpan(
                          text:
                              rest == 0
                                  ? 'No rest timer'
                                  : 'Rest ${formatDuration(rest)}',
                        ),
                      ],
                    ),
                    style: context.textStyles.bodySmall?.copyWith(
                      color: t.textMuted,
                    ),
                  ),
                  const SizedBox(height: Gap.xs),
                  for (final g in groups)
                    SetLine(
                      type: g.type,
                      // Keeps the lines aligned next to a warm-up.
                      mark: hasMarks ? g.type.mark ?? '' : null,
                      text: switch (targetText(
                        item.exercise.type,
                        g.targets,
                        format,
                      )) {
                        final target? => '${g.count} × $target',
                        null => g.count == 1 ? '1 set' : '${g.count} sets',
                      },
                    ),
                  if (item.notes case final notes?)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.xs),
                      child: Text(
                        notes,
                        style: context.textStyles.bodySmall?.copyWith(
                          color: t.text,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
