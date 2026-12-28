import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/epoch_day.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../stats/application/today.dart';
import '../application/measurement_logic.dart';

enum _Range {
  month('30 days', 30),
  quarter('3 months', 91),
  year('Year', 365),
  all('All time', null);

  const _Range(this.label, this.days);

  final String label;
  final int? days;
}

enum _RowAction { edit, delete }

class MeasurementMetricScreen extends ConsumerStatefulWidget {
  const MeasurementMetricScreen({super.key, required this.metric});

  final BodyMetric metric;

  @override
  ConsumerState<MeasurementMetricScreen> createState() =>
      _MeasurementMetricScreenState();
}

class _MeasurementMetricScreenState
    extends ConsumerState<MeasurementMetricScreen> {
  var _range = _Range.quarter;

  BodyMetric get _metric => widget.metric;

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(measurementsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_metric.label),
        actions: [
          IconButton(
            onPressed: () => context.push(Routes.measurementEntry()),
            tooltip: 'Add entry',
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: switch (entries) {
        AsyncValue(:final value?) => _content(readingsOf(value, _metric)),
        AsyncError() => ErrorRetry(
          onRetry: () => ref.invalidate(measurementsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _content(List<Reading> all) {
    if (all.isEmpty) {
      return EmptyState(
        icon: Icons.show_chart,
        title: 'No entries yet',
        message: 'Add a value to see your progress.',
        action: FilledButton(
          onPressed: () => context.push(Routes.measurementEntry()),
          child: const Text('Add entry'),
        ),
      );
    }
    final format = ref.watch(formattersProvider);
    final today = ref.watch(todayProvider);
    final days = _range.days;
    final shown =
        days == null ? all : all.where((r) => r.day > today - days).toList();
    String text(double value) => format.bodyMetric(_metric, value);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.zero,
          sliver: SliverList.list(
            children: [
              FilterBar(
                children: [
                  FilterChipRow(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                    options: _Range.values,
                    selected: _range,
                    labelOf: (r) => r.label,
                    onSelected: (r) => setState(() => _range = r),
                  ),
                ],
              ),
              const SizedBox(height: Gap.s),
              Panel(
                padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.l),
                child:
                    shown.isEmpty
                        ? SizedBox(
                          height: 200,
                          child: Center(
                            child: Text(
                              'No entries in this period',
                              style: TextStyle(color: context.tokens.textMuted),
                            ),
                          ),
                        )
                        : SimpleLineChart(
                          points: [
                            for (final r in shown.reversed)
                              ChartPoint(
                                date: dateFromEpochDay(r.day),
                                value: r.value,
                              ),
                          ],
                          formatter: text,
                        ),
              ),
              if (shown.isNotEmpty) ...[
                const SizedBox(height: Gap.s),
                _Summary(metric: _metric, readings: shown),
              ],
              const SectionHeader('History'),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: Gap.xl),
          sliver: DecoratedSliver(
            decoration: BoxDecoration(color: context.tokens.surface),
            sliver: SliverList.separated(
              itemCount: all.length,
              separatorBuilder: (_, _) => const Divider(indent: Gap.l),
              itemBuilder: (_, i) {
                final reading = all[i];
                final change =
                    i + 1 == all.length
                        ? null
                        : changeText(
                          _metric,
                          all[i + 1].value,
                          reading.value,
                          format,
                        );
                return _HistoryRow(
                  date: format.date(dateFromEpochDay(reading.day)),
                  value: text(reading.value),
                  change: change,
                  onEdit: () => _edit(reading.day),
                  onMore: () => _showActions(reading, text(reading.value)),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  void _edit(int day) => context.push(Routes.measurementEntry(day: day));

  Future<void> _showActions(Reading reading, String value) async {
    final date = ref
        .read(formattersProvider)
        .date(dateFromEpochDay(reading.day));
    final action = await showActionSheet(
      context,
      title: '$value on $date',
      actions: const [
        SheetAction(
          value: _RowAction.edit,
          label: 'Edit entry',
          icon: Icons.edit_outlined,
        ),
        SheetAction(
          value: _RowAction.delete,
          label: 'Delete value',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case null:
        return;
      case _RowAction.edit:
        _edit(reading.day);
      case _RowAction.delete:
        final isConfirmed = await confirmDialog(
          context,
          title: 'Delete this value?',
          message:
              '${_metric.label}: $value on $date. Other values of that day '
              'stay.',
          confirmLabel: 'Delete',
          isDestructive: true,
        );
        if (!isConfirmed) return;
        await removeReading(
          ref.read(measurementRepositoryProvider),
          reading.day,
          _metric,
        );
    }
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.metric, required this.readings});

  final BodyMetric metric;

  /// Newest first.
  final List<Reading> readings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final values = readings.map((r) => r.value);
    String text(double v) => format.bodyMetric(metric, v);
    return Panel(
      padding: const EdgeInsets.all(Gap.l),
      child: Row(
        children: [
          for (final (label, value) in [
            ('Latest', text(readings.first.value)),
            (
              'Change',
              changeText(
                    metric,
                    readings.last.value,
                    readings.first.value,
                    format,
                  ) ??
                  'None',
            ),
            ('Lowest', text(values.reduce(min))),
            ('Highest', text(values.reduce(max))),
          ])
            Expanded(child: StatTile(label: label, value: value)),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.date,
    required this.value,
    required this.change,
    required this.onEdit,
    required this.onMore,
  });

  final String date;
  final String value;
  final String? change;
  final VoidCallback onEdit;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.only(left: Gap.l),
        child: Row(
          children: [
            Expanded(child: Text(date, style: context.textStyles.bodyMedium)),
            if (change != null)
              Text(
                change!,
                style: context.textStyles.bodySmall?.copyWith(
                  color: context.tokens.textMuted,
                ),
              ),
            const SizedBox(width: Gap.m),
            Text(value, style: context.textStyles.titleSmall),
            IconButton(
              onPressed: onMore,
              tooltip: 'More for $date',
              icon: const Icon(Icons.more_vert, size: 20),
              color: context.tokens.textMuted,
            ),
          ],
        ),
      ),
    ),
  );
}
