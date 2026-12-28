import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/widgets/weekly_activity_chart.dart';
import '../application/profile_totals.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weight = ref.watch(
      measurementsProvider.select(
        (all) =>
            all.valueOrNull
                ?.map((e) => e.values[BodyMetric.bodyWeight])
                .nonNulls
                .firstOrNull,
      ),
    );
    final format = ref.watch(formattersProvider);

    return Scaffold(
      appBar: TabAppBar(
        context,
        'Profile',
        actions: [
          IconButton(
            onPressed: () => context.push(Routes.settings),
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(
          top: Gap.s,
          bottom: Gap.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  'Activity',
                  padding: EdgeInsets.only(bottom: Gap.s),
                ),
                WeeklyActivityChart(),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          Panel(
            child: Column(
              children: [
                _ShortcutRow([
                  _Shortcut(
                    icon: Icons.insights,
                    title: 'Statistics',
                    subtitle: 'Muscles and exercises',
                    onTap: () => context.push(Routes.stats),
                  ),
                  _Shortcut(
                    icon: Icons.calendar_month_outlined,
                    title: 'Calendar',
                    subtitle: 'Days and streaks',
                    onTap: () => context.push(Routes.calendar),
                  ),
                ]),
                const SizedBox(height: Gap.s),
                _ShortcutRow([
                  _Shortcut(
                    icon: Icons.straighten,
                    title: 'Measurements',
                    subtitle:
                        weight == null
                            ? 'Weight and sizes'
                            : 'Body weight ${format.weight(weight)}',
                    onTap: () => context.push(Routes.measurements),
                  ),
                  _Shortcut(
                    icon: Icons.summarize_outlined,
                    title: 'Monthly report',
                    subtitle: 'Against last month',
                    onTap: () => context.push(Routes.statsReport()),
                  ),
                ]),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          const _TotalsCard(),
        ],
      ),
    );
  }
}

class _TotalsCard extends ConsumerWidget {
  const _TotalsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(profileTotalsProvider);
    final format = ref.watch(formattersProvider);
    if (data.hasError && !data.hasValue) {
      return Panel(
        child: Row(
          children: [
            const Expanded(child: Text('Your totals did not load.')),
            TextButton(
              onPressed: () => ref.invalidate(profileTotalsProvider),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    final value = data.valueOrNull;
    final totals = value?.totals;
    String show(String Function(PeriodTotals) text) =>
        totals == null ? '–' : text(totals);
    String weeks(int n) => '$n ${n == 1 ? 'week' : 'weeks'}';

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'All time',
            padding: EdgeInsets.only(bottom: Gap.m),
          ),
          _TileRow([
            StatTile(
              label: 'Workouts',
              value: show(
                (t) => formatDecimal(t.workouts.toDouble(), grouping: true),
              ),
            ),
            StatTile(
              label: 'Time',
              value: show((t) => format.durationLong(t.durationS)),
            ),
            StatTile(
              label: 'Volume',
              value: show((t) => format.volume(t.volumeKg)),
            ),
          ]),
          const SizedBox(height: Gap.l),
          _TileRow([
            StatTile(
              label: 'Streak',
              value: value == null ? '–' : weeks(value.currentStreak),
            ),
            StatTile(
              label: 'Best streak',
              value: value == null ? '–' : weeks(value.longestStreak),
            ),
            StatTile(
              label: 'Records',
              value: show(
                (t) => formatDecimal(t.records.toDouble(), grouping: true),
              ),
            ),
          ]),
          if (totals?.workouts == 0) ...[
            const SizedBox(height: Gap.m),
            Text(
              'Finish your first workout to see your progress here.',
              style: context.textStyles.bodySmall?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow(this.tiles);

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, tile) in tiles.indexed) ...[
        if (i > 0) const SizedBox(width: Gap.m),
        Expanded(child: tile),
      ],
    ],
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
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
  Widget build(BuildContext context) => Material(
    color: context.tokens.raised,
    borderRadius: BorderRadius.circular(Radii.m),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: context.tokens.textMuted),
            const SizedBox(height: Gap.s),
            Text(title, style: context.textStyles.titleSmall),
            Text(
              subtitle,
              style: context.textStyles.bodySmall?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Two shortcuts of equal height.
class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow(this.shortcuts);

  final List<_Shortcut> shortcuts;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, shortcut) in shortcuts.indexed) ...[
          if (i > 0) const SizedBox(width: Gap.s),
          Expanded(child: shortcut),
        ],
      ],
    ),
  );
}
