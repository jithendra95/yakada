import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/application/today.dart';
import '../application/workout_actions.dart';

/// "Today", "Yesterday", "Mon, 2 Jun", or "2 Jun 2024".
String relativeDay(Formatters format, Workout workout, int today) =>
    switch (today - workout.day) {
      0 => 'Today',
      1 => 'Yesterday',
      >= 2 && < 300 => format.dateShort(workout.startedAt),
      _ => format.date(workout.startedAt),
    };

/// One completed workout in a list. A long press opens its menu.
class WorkoutCard extends ConsumerWidget {
  const WorkoutCard(this.summary, {super.key});

  final WorkoutSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final today = ref.watch(todayProvider);
    final includeWarmups = ref.watch(
      settingsProvider.select((s) => s.includeWarmups),
    );
    final tokens = context.tokens;
    final workout = summary.workout;
    final muted = context.textStyles.bodySmall?.copyWith(
      color: tokens.textMuted,
    );
    final sets = workout.totals.sets(includeWarmups: includeWarmups);
    final volume = workout.totals.volumeKg(includeWarmups: includeWarmups);
    final more = summary.exerciseCount - summary.preview.length;

    return Panel(
      onTap: () => context.push(Routes.workoutDetail(workout.id)),
      onLongPress:
          () => showWorkoutActions(
            context,
            ref,
            workoutId: workout.id,
            title: workout.title,
          ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  workout.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textStyles.titleMedium,
                ),
              ),
              if (workout.recordCount > 0) ...[
                const SizedBox(width: Gap.s),
                Icon(Icons.military_tech, size: 18, color: tokens.accentText),
                Text(
                  '${workout.recordCount}',
                  semanticsLabel:
                      workout.recordCount == 1
                          ? '1 record'
                          : '${workout.recordCount} records',
                  style: context.textStyles.labelLarge,
                ),
              ],
            ],
          ),
          Text(
            '${relativeDay(format, workout, today)}, '
            '${format.time(workout.startedAt)}',
            style: muted,
          ),
          const SizedBox(height: Gap.m),
          Wrap(
            spacing: Gap.xl,
            runSpacing: Gap.xs,
            children: [
              _Fact(format.durationLong(workout.durationS), 'Duration'),
              if (volume > 0) _Fact(format.volume(volume), 'Volume'),
              _Fact('$sets', 'Sets'),
            ],
          ),
          if (summary.preview.isNotEmpty) const SizedBox(height: Gap.m),
          for (final (:exerciseId, :name, :sets) in summary.preview)
            ExerciseSetsLine(
              name: name,
              sets: sets,
              exercise: ref.watch(exerciseByIdProvider(exerciseId)),
            ),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.only(
                left: ExerciseSetsLine.thumbnail + Gap.m,
                top: Gap.xs,
              ),
              child: Text(
                more == 1 ? '1 more exercise' : '$more more exercises',
                style: muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.text, this.label);

  final String text;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $text',
    excludeSemantics: true,
    child: StatTile(label: label, value: text),
  );
}
