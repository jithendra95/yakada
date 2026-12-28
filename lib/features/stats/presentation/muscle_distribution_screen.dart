import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';
import '../application/stats_providers.dart';
import '../application/today.dart';
import '../widgets/held_async.dart';
import '../widgets/muscle_split.dart';
import '../widgets/radar_chart.dart';
import '../widgets/share_table.dart';

/// Loads a period and the one before together, so the chart never mixes two
/// filters.
final _comparisonProvider = FutureProvider.autoDispose.family<
  ({StatsRange range, Map<Muscle, double> now, Map<Muscle, double>? before}),
  StatsRange
>((ref, range) async {
  final today = ref.watch(todayProvider);
  final previous = range.previous(today);
  final (now, before) =
      await (
        ref.watch(muscleSetsProvider(range.range(today)).future),
        previous == null
            ? Future<Map<Muscle, double>?>.value()
            : ref.watch(muscleSetsProvider(previous).future),
      ).wait;
  return (range: range, now: now, before: before);
});

class MuscleDistributionScreen extends ConsumerStatefulWidget {
  const MuscleDistributionScreen({super.key});

  @override
  ConsumerState<MuscleDistributionScreen> createState() =>
      _MuscleDistributionScreenState();
}

class _MuscleDistributionScreenState
    extends ConsumerState<MuscleDistributionScreen> {
  StatsRange _range = StatsRange.days30;

  @override
  Widget build(BuildContext context) {
    final provider = _comparisonProvider(_range);
    return Scaffold(
      appBar: AppBar(title: const Text('Muscle distribution')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilterBar(
            children: [
              FilterChipRow(
                options: StatsRange.values,
                selected: _range,
                labelOf: (r) => r.label,
                padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                onSelected: (r) => setState(() => _range = r),
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          Expanded(
            child: HeldAsync(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder: (data) => _content(data.range, data.now, data.before),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    StatsRange range,
    Map<Muscle, double> now,
    Map<Muscle, double>? before,
  ) {
    if (now.isEmpty) {
      return const EmptyState(
        icon: Icons.hexagon_outlined,
        title: 'No sets in this period',
        message: 'Finish a workout or choose a longer period.',
      );
    }
    final current = groupShares(now);
    final previous = before == null ? null : groupShares(before);
    final hasPrevious = previous?.values.any((v) => v > 0) ?? false;
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    final left = ungroupedSets(now);
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        Panel(
          child: Column(
            children: [
              ShareRadar(current: current, previous: previous),
              const SizedBox(height: Gap.s),
              if (hasPrevious)
                PeriodLegend(
                  current: 'Last ${range.label.toLowerCase()}',
                  previous: 'Before that',
                )
              else if (range != StatsRange.all)
                Text('No sets in the period before.', style: muted),
              const SizedBox(height: Gap.m),
              ShareTable(current: current, previous: previous),
              if (left > 0) ...[
                const SizedBox(height: Gap.s),
                Text(
                  'Leaves out ${formatDecimal(left, maxDecimals: 1)} sets of '
                  'cardio, full body, and other exercises.',
                  style: muted,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        Panel(child: MuscleSplit(sets: now, limit: Muscle.values.length)),
      ],
    );
  }
}
