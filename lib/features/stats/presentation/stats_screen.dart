import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/stats_providers.dart';
import '../application/today.dart';
import '../widgets/held_async.dart';
import '../widgets/muscle_split.dart';
import '../widgets/stat_row.dart';
import '../widgets/weekly_activity_chart.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final lastWeek = (from: today - 6, to: today);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistics')),
      body: ListView(
        padding: const EdgeInsets.only(top: Gap.s, bottom: Gap.xl),
        children: [
          Panel(
            child: HeldAsync(
              value: ref.watch(periodTotalsProvider(allTime)),
              onRetry: () => ref.invalidate(periodTotalsProvider(allTime)),
              loadingHeight: 44,
              builder: _AllTime.new,
            ),
          ),
          const SizedBox(height: Gap.s),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardTitle('Last 7 days', 'Sets per muscle'),
                const SizedBox(height: Gap.m),
                HeldAsync(
                  value: ref.watch(muscleSetsProvider(lastWeek)),
                  onRetry: () => ref.invalidate(muscleSetsProvider(lastWeek)),
                  builder: (sets) => MuscleSplit(sets: sets),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          const Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CardTitle('Weekly activity', 'Last 12 weeks'),
                SizedBox(height: Gap.m),
                WeeklyActivityChart(),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: Column(
              children: [
                _Link(
                  icon: Icons.bar_chart,
                  title: 'Sets per muscle',
                  subtitle: 'Weekly, monthly, and yearly sets',
                  onTap: () => context.push(Routes.statsMuscles),
                ),
                _Link(
                  icon: Icons.hexagon_outlined,
                  title: 'Muscle distribution',
                  subtitle: 'Compare with the period before',
                  onTap: () => context.push(Routes.statsDistribution),
                ),
                _Link(
                  icon: Icons.leaderboard_outlined,
                  title: 'Main exercises',
                  subtitle: 'What you train most often',
                  onTap: () => context.push(Routes.statsExercises),
                ),
                _Link(
                  icon: Icons.summarize_outlined,
                  title: 'Monthly report',
                  subtitle: 'Totals against the month before',
                  onTap: () => context.push(Routes.statsReport()),
                ),
                _Link(
                  icon: Icons.calendar_month_outlined,
                  title: 'Calendar',
                  subtitle: 'Training days and streaks',
                  onTap: () => context.push(Routes.calendar),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AllTime extends ConsumerWidget {
  const _AllTime(this.totals);

  final PeriodTotals totals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    return StatRow([
      ('Workouts', '${totals.workouts}'),
      (
        'Total time',
        totals.durationS < 10 * 3600
            ? format.durationLong(totals.durationS)
            : '${(totals.durationS / 3600).round()} h',
      ),
      ('Volume', format.volume(totals.volumeKg)),
      ('Records', '${totals.records}'),
    ]);
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.textStyles.titleMedium),
        ),
        Text(
          subtitle,
          style: context.textStyles.bodySmall?.copyWith(
            color: context.tokens.textMuted,
          ),
        ),
      ],
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: context.tokens.text),
    title: Text(title),
    subtitle: Text(
      subtitle,
      style: context.textStyles.bodySmall?.copyWith(
        color: context.tokens.textMuted,
      ),
    ),
    trailing: Icon(Icons.chevron_right, color: context.tokens.textMuted),
    onTap: onTap,
  );
}
