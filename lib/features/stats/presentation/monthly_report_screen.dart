import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/routes.dart';
import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../data/stats/stats_buckets.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';
import '../application/stats_providers.dart';
import '../application/today.dart';
import '../widgets/held_async.dart';
import '../widgets/muscle_split.dart';
import '../widgets/radar_chart.dart';
import '../widgets/share_table.dart';

/// One month against the month before.
typedef MonthlyReport =
    ({
      int month,
      PeriodTotals totals,
      PeriodTotals previous,
      Map<Muscle, double> sets,
      Map<Muscle, double> previousSets,
    });

/// Takes the epoch day of the first of a month.
final monthlyReportProvider = FutureProvider.autoDispose
    .family<MonthlyReport, int>((ref, month) async {
      final before = shiftBucket(StatsBucket.month, month, -1);
      final range = (
        from: month,
        to: shiftBucket(StatsBucket.month, month, 1) - 1,
      );
      final previousRange = (from: before, to: month - 1);
      final (totals, previous, sets, previousSets) =
          await (
            ref.watch(periodTotalsProvider(range).future),
            ref.watch(periodTotalsProvider(previousRange).future),
            ref.watch(muscleSetsProvider(range).future),
            ref.watch(muscleSetsProvider(previousRange).future),
          ).wait;
      return (
        month: month,
        totals: totals,
        previous: previous,
        sets: sets,
        previousSets: previousSets,
      );
    });

/// Reads `yyyy-MM`. Returns null for anything else.
DateTime? parseMonth(String? text) {
  final match = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(text ?? '');
  if (match == null) return null;
  final month = int.parse(match[2]!);
  if (month < 1 || month > 12) return null;
  return DateTime(int.parse(match[1]!), month);
}

class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({super.key, this.month});

  /// Form `yyyy-MM`. Null shows the current month.
  final String? month;

  @override
  ConsumerState<MonthlyReportScreen> createState() =>
      _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends ConsumerState<MonthlyReportScreen> {
  /// First day of the chosen month. Null follows the current month.
  late int? _month = switch (parseMonth(widget.month)) {
    final date? => epochDayOf(date),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final thisMonth = bucketStartOf(
      StatsBucket.month,
      ref.watch(todayProvider),
      firstWeekday: DateTime.monday,
    );
    final chosen = _month ?? thisMonth;
    final month = chosen > thisMonth ? thisMonth : chosen;
    final provider = monthlyReportProvider(month);
    void step(int by) {
      Haptics.selection();
      setState(() => _month = shiftBucket(StatsBucket.month, month, by));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Monthly report')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.s),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => step(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    DateFormat('MMMM y').format(dateFromEpochDay(month)),
                    textAlign: TextAlign.center,
                    style: context.textStyles.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: month >= thisMonth ? null : () => step(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: HeldAsync(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder:
                  (report) =>
                      _Report(report, isCurrent: report.month == thisMonth),
            ),
          ),
        ],
      ),
    );
  }
}

class _Report extends ConsumerWidget {
  const _Report(this.report, {required this.isCurrent});

  final MonthlyReport report;
  final bool isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final (:totals, :previous, :month, :sets, :previousSets) = report;
    final name = DateFormat('MMMM').format(dateFromEpochDay(month));
    final beforeName = DateFormat(
      'MMMM',
    ).format(dateFromEpochDay(shiftBucket(StatsBucket.month, month, -1)));
    if (totals.workouts == 0) {
      return EmptyState(
        icon: Icons.summarize_outlined,
        title: 'No workouts in $name',
        message:
            previous.workouts == 0
                ? 'Choose another month.'
                : 'You trained ${_count(previous.workouts, 'time')} in '
                    '$beforeName.',
      );
    }
    final hasPrevious = previous.workouts > 0;
    final current = groupShares(sets);
    final before = groupShares(previousSets);
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    String whole(num v) => formatDecimal(v.toDouble(), grouping: true);

    final rows = <(String, String, String, num, num)>[
      (
        'Workouts',
        whole(totals.workouts),
        whole(previous.workouts),
        totals.workouts,
        previous.workouts,
      ),
      (
        'Duration',
        format.durationLong(totals.durationS),
        format.durationLong(previous.durationS),
        totals.durationS,
        previous.durationS,
      ),
      (
        'Volume',
        format.volume(totals.volumeKg),
        format.volume(previous.volumeKg),
        totals.volumeKg,
        previous.volumeKg,
      ),
      (
        'Sets',
        whole(totals.sets),
        whole(previous.sets),
        totals.sets,
        previous.sets,
      ),
      (
        'Records',
        whole(totals.records),
        whole(previous.records),
        totals.records,
        previous.records,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        Panel(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.l,
            vertical: Gap.s,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: Row(
                  children: [
                    const Expanded(flex: 5, child: SizedBox()),
                    Expanded(
                      flex: 5,
                      child: Text(
                        isCurrent ? '$name so far' : name,
                        style: muted,
                        textAlign: TextAlign.right,
                      ),
                    ),
                    if (hasPrevious) ...[
                      Expanded(
                        flex: 5,
                        child: Text(
                          beforeName,
                          style: muted,
                          textAlign: TextAlign.right,
                        ),
                      ),
                      const SizedBox(width: 56),
                    ],
                  ],
                ),
              ),
              for (final (label, now, then, a, b) in rows)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.s),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Text(
                            label,
                            style: context.textStyles.bodyMedium,
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: _fit(
                            Text(now, style: context.textStyles.titleSmall),
                          ),
                        ),
                        if (hasPrevious) ...[
                          Expanded(
                            flex: 5,
                            child: _fit(Text(then, style: muted)),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(
                              changeLabel(a, b),
                              textAlign: TextAlign.right,
                              style: context.textStyles.labelMedium,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (!hasPrevious)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                  child: Text(
                    'No workouts in $beforeName to compare with.',
                    style: muted,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        if (sets.isNotEmpty) ...[
          Panel(child: MuscleSplit(sets: sets)),
          const SizedBox(height: Gap.s),
          Panel(
            child: Column(
              children: [
                ShareRadar(
                  current: current,
                  previous: hasPrevious ? before : null,
                ),
                if (hasPrevious) ...[
                  const SizedBox(height: Gap.s),
                  PeriodLegend(current: name, previous: beforeName),
                ],
                const SizedBox(height: Gap.m),
                ShareTable(
                  current: current,
                  previous: hasPrevious ? before : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.m),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l),
          child: PrimaryButton(
            tone: ButtonTone.ink,
            onPressed: () => context.push(Routes.calendar),
            icon: Icons.calendar_month_outlined,
            label: 'Open calendar',
          ),
        ),
      ],
    );
  }

  static Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerRight,
    child: child,
  );

  static String _count(int n, String noun) =>
      n == 1 ? '1 $noun' : '$n ${noun}s';
}

/// The change from [before] to [now], such as "+12%". Percentages above 999
/// say little, so they become "×11".
String changeLabel(num now, num before) {
  if (before == 0) return now == 0 ? '±0%' : 'new';
  final percent = ((now - before) / before * 100).round();
  if (percent > 999) return '×${(now / before).round()}';
  if (percent == 0) return '±0%';
  return '${percent > 0 ? '+' : '−'}${percent.abs()}%';
}
