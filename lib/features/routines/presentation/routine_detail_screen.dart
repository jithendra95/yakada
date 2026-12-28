import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/application/metric_axis.dart';
import '../../stats/application/today.dart';
import '../application/routine_providers.dart';
import '../application/routine_text.dart';
import '../widgets/routine_actions.dart';
import '../widgets/routine_overview.dart';

class RoutineDetailScreen extends ConsumerWidget {
  const RoutineDetailScreen({super.key, required this.routineId});

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(routineDetailProvider(routineId));
    final detail = state.valueOrNull;
    if (detail == null) {
      return Scaffold(
        appBar: AppBar(),
        body: switch (state) {
          AsyncData() => const EmptyState(
            icon: Icons.search_off,
            title: 'Routine not found',
            message: 'It may have been deleted.',
          ),
          AsyncError() => ErrorRetry(
            onRetry: () => ref.invalidate(routineDetailProvider(routineId)),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      );
    }

    final last = ref.watch(
      routinesProvider.select(
        (all) =>
            all.valueOrNull
                ?.firstWhereOrNull((r) => r.routine.id == routineId)
                ?.lastPerformed,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(detail.routine.name, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(
            onPressed: () => context.push(Routes.routineEdit(routineId)),
            child: const Text('Edit'),
          ),
          IconButton(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            onPressed:
                () => showRoutineMenu(
                  context,
                  ref,
                  detail.routine,
                  // Leave first, so the screen never shows "not found".
                  onBeforeDelete: () => context.pop(),
                ),
          ),
        ],
      ),
      body: RoutineOverview(
        detail: detail,
        lastPerformed:
            last == null
                ? 'Never'
                : relativeDay(
                  last,
                  ref.watch(todayProvider),
                  ref.watch(formattersProvider),
                ),
        chart: last == null ? null : _VolumeCard(routineId: routineId),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(Gap.l),
        child: PrimaryButton(
          label: 'Start routine',
          icon: Icons.play_arrow,
          onPressed:
              detail.exercises.isEmpty
                  ? null
                  : () => WorkoutLauncher.startRoutine(context, ref, routineId),
        ),
      ),
    );
  }
}

class _VolumeCard extends ConsumerWidget {
  const _VolumeCard({required this.routineId});

  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canonical = ref.watch(routineVolumeProvider(routineId)).valueOrNull;
    // Timed and distance routines have no volume to plot.
    if (canonical == null || canonical.isEmpty) return const SizedBox.shrink();
    final axis = MetricAxis.of(
      ExerciseMetric.sessionVolume,
      ref.watch(formattersProvider),
      const [],
    );
    final points = axis.points(canonical);
    return Panel(
      padding: const EdgeInsets.fromLTRB(0, Gap.l, Gap.l, Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Gap.l, bottom: Gap.m),
            child: Row(
              children: [
                const Expanded(
                  child: SectionHeader('Volume', padding: EdgeInsets.zero),
                ),
                Text(
                  axis.formatFull(points.last.value),
                  style: context.textStyles.titleMedium,
                ),
                Text(
                  ' last time',
                  style: context.textStyles.bodySmall?.copyWith(
                    color: context.tokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
          SimpleLineChart(points: points, formatter: axis.format, height: 140),
        ],
      ),
    );
  }
}
