import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/stats_providers.dart';
import 'held_async.dart';

enum _Metric {
  duration('Duration'),
  volume('Volume'),
  reps('Reps');

  const _Metric(this.label);

  final String label;
}

/// Weekly duration, volume, or reps, with its own metric switch.
///
/// It has no card of its own. Tap a bar to read the value of that week.
class WeeklyActivityChart extends ConsumerStatefulWidget {
  const WeeklyActivityChart({super.key});

  static const weeks = 12;

  @override
  ConsumerState<WeeklyActivityChart> createState() =>
      _WeeklyActivityChartState();
}

class _WeeklyActivityChartState extends ConsumerState<WeeklyActivityChart> {
  _Metric _metric = _Metric.duration;

  /// Start of the tapped week. Null selects the current week.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final provider = weeklyTotalsProvider(WeeklyActivityChart.weeks);
    return HeldAsync(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      loadingHeight: 288,
      builder: (weeks) {
        if (weeks.isEmpty) return const SizedBox.shrink();
        final format = ref.watch(formattersProvider);
        final found = weeks.indexWhere((w) => w.bucketStart == _selected);
        final index = found < 0 ? weeks.length - 1 : found;
        final week = weeks[index];
        // Whole hours would label every line of a small chart "0 h".
        final inMinutes = weeks.every((w) => w.totals.durationS < 2 * 3600);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              index == weeks.length - 1
                  ? 'This week'
                  : 'Week of ${format.date(dateFromEpochDay(week.bucketStart))}',
              style: context.textStyles.bodySmall?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
            Text(
              _exact(format, week.totals),
              style: context.textStyles.headlineSmall,
            ),
            const SizedBox(height: Gap.m),
            SimpleBarChart(
              bars: [
                for (final w in weeks)
                  (
                    label: DateFormat(
                      'd MMM',
                    ).format(dateFromEpochDay(w.bucketStart)),
                    value: _value(format, w.totals, inMinutes),
                  ),
              ],
              highlightedIndex: index,
              formatter: (value) => _axis(value, inMinutes),
              onTap: (i) {
                Haptics.selection();
                setState(() => _selected = weeks[i].bucketStart);
              },
            ),
            const SizedBox(height: Gap.s),
            FilterChipRow(
              options: _Metric.values,
              selected: _metric,
              labelOf: (m) => m.label,
              onSelected: (m) => setState(() => _metric = m),
            ),
          ],
        );
      },
    );
  }

  double _value(Formatters format, PeriodTotals t, bool inMinutes) =>
      switch (_metric) {
        _Metric.duration => t.durationS / (inMinutes ? 60 : 3600),
        _Metric.volume => weightToDisplay(t.volumeKg, format.weightUnit),
        _Metric.reps => t.reps.toDouble(),
      };

  String _exact(Formatters format, PeriodTotals t) => switch (_metric) {
    _Metric.duration => format.durationLong(t.durationS),
    _Metric.volume => format.volume(t.volumeKg),
    _Metric.reps => '${formatDecimal(t.reps.toDouble(), grouping: true)} reps',
  };

  String _axis(double value, bool inMinutes) => switch (_metric) {
    _Metric.duration =>
      '${formatDecimal(value, maxDecimals: 1)} ${inMinutes ? 'min' : 'h'}',
    _ => NumberFormat.compact().format(value),
  };
}
