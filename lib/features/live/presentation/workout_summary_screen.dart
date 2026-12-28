import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

final _workoutCountProvider = FutureProvider.autoDispose<int>((ref) {
  ref.watch(historyRevisionProvider);
  return ref.watch(workoutRepositoryProvider).count();
});

/// Shows the result right after a workout is saved.
class WorkoutSummaryScreen extends ConsumerWidget {
  const WorkoutSummaryScreen({super.key, required this.workoutId});

  final String workoutId;

  static void _close(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(Routes.home);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(workoutDetailProvider(workoutId));
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => _close(context),
        ),
      ),
      body: detail.when(
        loading: () => const SizedBox.shrink(),
        error:
            (_, _) => ErrorRetry(
              message: 'The workout could not be loaded.',
              onRetry: () => ref.invalidate(workoutDetailProvider(workoutId)),
            ),
        data:
            (detail) =>
                detail == null
                    ? EmptyState(
                      icon: Icons.search_off,
                      title: 'Workout not found',
                      message: 'It may have been deleted.',
                      action: OutlinedButton(
                        onPressed: () => _close(context),
                        child: const Text('Close'),
                      ),
                    )
                    : _Summary(detail: detail),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.detail});

  final WorkoutDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final format = ref.watch(formattersProvider);
    final includeWarmups = ref.watch(
      settingsProvider.select((s) => s.includeWarmups),
    );
    final count = ref.watch(_workoutCountProvider).valueOrNull;
    final workout = detail.workout;
    final records = detail.records.where((r) => !r.isBaseline).toList();
    final names = {
      for (final e in detail.exercises) e.exercise.id: e.exercise.name,
    };
    final muscles =
        muscleSetCounts([
            for (final e in detail.exercises)
              (
                exercise: e.exercise,
                sets:
                    e.sets
                        .where(
                          (s) =>
                              s.isCompleted &&
                              countsInStats(
                                s.type,
                                includeWarmups: includeWarmups,
                              ),
                        )
                        .length,
              ),
          ]).entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                color: tokens.bar,
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
                child: Column(
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.6, end: 1),
                      duration: context.motion(420),
                      curve: Curves.easeOutBack,
                      builder:
                          (_, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor:
                            records.isEmpty ? tokens.accent : tokens.record,
                        child: Icon(
                          records.isEmpty
                              ? Icons.check_rounded
                              : Icons.military_tech,
                          size: 28,
                          color:
                              records.isEmpty
                                  ? tokens.onAccent
                                  : tokens.onRecord,
                        ),
                      ),
                    ),
                    const SizedBox(height: Gap.s),
                    Text(
                      workout.title,
                      textAlign: TextAlign.center,
                      style: context.textStyles.headlineSmall,
                    ),
                    if (count != null)
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.xs),
                        child: Text(
                          count == 1
                              ? 'Your first workout is saved.'
                              : 'You have logged $count workouts.',
                          textAlign: TextAlign.center,
                          style: context.textStyles.bodyMedium?.copyWith(
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Panel(
                child: Row(
                  children: [
                    for (final (label, value) in [
                      ('Duration', format.durationLong(workout.durationS)),
                      (
                        'Volume',
                        format.volume(
                          workout.totals.volumeKg(
                            includeWarmups: includeWarmups,
                          ),
                        ),
                      ),
                      (
                        'Sets',
                        '${workout.totals.sets(includeWarmups: includeWarmups)}',
                      ),
                      ('Records', '${records.length}'),
                    ])
                      Expanded(child: StatTile(label: label, value: value)),
                  ],
                ),
              ),
              if (records.isNotEmpty) ...[
                const SizedBox(height: Gap.s),
                Panel(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Column(
                    children: [
                      const SectionHeader('New records'),
                      for (final record in records)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Gap.l,
                            vertical: Gap.s,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.military_tech, color: tokens.record),
                              const SizedBox(width: Gap.m),
                              Expanded(
                                child: _TwoLines(
                                  names[record.exerciseId] ?? '',
                                  record.kind.label,
                                ),
                              ),
                              const SizedBox(width: Gap.m),
                              _TwoLines(
                                format.record(record.kind, record.value),
                                switch (record.previousValue) {
                                  final old? =>
                                    'was ${format.record(record.kind, old)}',
                                  null => null,
                                },
                                align: CrossAxisAlignment.end,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (muscles.isNotEmpty) ...[
                const SizedBox(height: Gap.s),
                Panel(
                  child: Column(
                    children: [
                      const SectionHeader(
                        'Muscles worked',
                        padding: EdgeInsets.only(bottom: Gap.m),
                      ),
                      BodyMap(
                        intensity: BodyMap.scale(Map.fromEntries(muscles)),
                      ),
                      const SizedBox(height: Gap.m),
                      Wrap(
                        spacing: Gap.s,
                        runSpacing: Gap.s,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final e in muscles)
                            MuscleChip(e.key, isPrimary: e.value >= 1),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: Gap.s),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader(
                      'Exercises',
                      padding: EdgeInsets.only(bottom: Gap.s),
                    ),
                    for (final e in detail.exercises)
                      ExerciseSetsLine(
                        name: e.exercise.name,
                        sets: e.sets.length,
                        exercise: e.exercise,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.l),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(64, 48),
                    ),
                    onPressed:
                        () => context.push(Routes.workoutDetail(workout.id)),
                    child: const Text(
                      'View details',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: PrimaryButton(
                    label: 'Done',
                    onPressed: () => WorkoutSummaryScreen._close(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TwoLines extends StatelessWidget {
  const _TwoLines(
    this.title,
    this.detail, {
    this.align = CrossAxisAlignment.start,
  });

  final String title;
  final String? detail;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: align,
    children: [
      Text(title, style: context.textStyles.titleSmall),
      if (detail case final detail?)
        Text(
          detail,
          style: context.textStyles.bodySmall?.copyWith(
            color: context.tokens.textMuted,
          ),
        ),
    ],
  );
}
