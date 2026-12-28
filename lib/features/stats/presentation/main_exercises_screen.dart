import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../shared/shared.dart';
import '../application/stats_providers.dart';
import '../widgets/held_async.dart';
import '../widgets/meter_row.dart';

class MainExercisesScreen extends ConsumerStatefulWidget {
  const MainExercisesScreen({super.key});

  @override
  ConsumerState<MainExercisesScreen> createState() =>
      _MainExercisesScreenState();
}

class _MainExercisesScreenState extends ConsumerState<MainExercisesScreen> {
  StatsRange _range = StatsRange.months3;

  @override
  Widget build(BuildContext context) {
    final provider = topExercisesProvider(_range);
    return Scaffold(
      appBar: AppBar(title: const Text('Main exercises')),
      backgroundColor: context.tokens.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilterChipRow(
            options: StatsRange.values,
            selected: _range,
            labelOf: (r) => r.label,
            padding: const EdgeInsets.symmetric(horizontal: Gap.l),
            onSelected: (r) => setState(() => _range = r),
          ),
          const SizedBox(height: Gap.s),
          Expanded(
            child: HeldAsync(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder:
                  (ranked) =>
                      ranked.isEmpty
                          ? const EmptyState(
                            icon: Icons.leaderboard_outlined,
                            title: 'No exercises in this period',
                            message:
                                'Finish a workout or choose a longer period.',
                          )
                          : ListView.builder(
                            padding: const EdgeInsets.only(bottom: Gap.xl),
                            itemCount: ranked.length,
                            itemBuilder:
                                (context, i) => _Row(
                                  rank: i + 1,
                                  entry: ranked[i],
                                  most: ranked.first.workouts,
                                ),
                          ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.rank, required this.entry, required this.most});

  final int rank;
  final RankedExercise entry;
  final int most;

  @override
  Widget build(BuildContext context) {
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final (:exercise, :workouts, :sets) = entry;
    return InkWell(
      onTap: () => context.push(Routes.exercise(exercise.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: scaledWidth(context, 28),
              child: Text('$rank', style: muted),
            ),
            ExerciseThumbnail(exercise, size: 40),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textStyles.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  MeterBar(workouts / most, height: 4),
                ],
              ),
            ),
            const SizedBox(width: Gap.m),
            SizedBox(
              width: scaledWidth(context, 84),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    workouts == 1 ? '1 workout' : '$workouts workouts',
                    style: context.textStyles.labelMedium,
                  ),
                  Text(sets == 1 ? '1 set' : '$sets sets', style: muted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
