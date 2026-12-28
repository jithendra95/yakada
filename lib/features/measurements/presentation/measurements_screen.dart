import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/epoch_day.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/measurement_logic.dart';
import '../widgets/sparkline.dart';

class MeasurementsScreen extends ConsumerWidget {
  const MeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(measurementsProvider);
    void add() => context.push(Routes.measurementEntry());

    return Scaffold(
      appBar: AppBar(title: const Text('Measurements')),
      floatingActionButton:
          entries.valueOrNull?.isNotEmpty ?? false
              ? FloatingActionButton.extended(
                onPressed: add,
                icon: const Icon(Icons.add),
                label: const Text('Add entry'),
              )
              : null,
      body: switch (entries) {
        AsyncValue(:final value?) =>
          value.isEmpty
              ? EmptyState(
                icon: Icons.straighten,
                title: 'No measurements yet',
                message:
                    'Track your body weight, body fat, and sizes. Your body '
                    'weight also counts in exercises such as pull-ups.',
                action: FilledButton(
                  onPressed: add,
                  child: const Text('Add entry'),
                ),
              )
              : _Overview(value),
        AsyncError() => ErrorRetry(
          onRetry: () => ref.invalidate(measurementsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.entries);

  final List<MeasurementEntry> entries;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.only(top: Gap.s),
        sliver: SliverList.list(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _MainTile(BodyMetric.bodyWeight, entries)),
                  const SizedBox(width: Gap.s),
                  Expanded(child: _MainTile(BodyMetric.bodyFat, entries)),
                ],
              ),
            ),
            const SizedBox(height: Gap.s),
            _SizesCard(entries),
            const SectionHeader('Entries'),
          ],
        ),
      ),
      SliverPadding(
        // Leaves room for the floating button.
        padding: const EdgeInsets.only(bottom: 96),
        sliver: SliverList.separated(
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 1),
          itemBuilder: (_, i) => _EntryCard(entries[i]),
        ),
      ),
    ],
  );
}

class _MainTile extends ConsumerWidget {
  const _MainTile(this.metric, this.entries);

  final BodyMetric metric;
  final List<MeasurementEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final readings = readingsOf(entries, metric);
    final latest = readings.firstOrNull;
    final change =
        readings.length < 2
            ? null
            : changeText(metric, readings[1].value, latest!.value, format);
    return Panel(
      padding: const EdgeInsets.all(Gap.l),
      onTap: () => context.push(Routes.measurementMetric(metric)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatTile(
            isLarge: true,
            label: metric.label,
            value:
                latest == null ? '–' : format.bodyMetric(metric, latest.value),
            caption: switch (latest) {
              null => 'No entries',
              _ when change != null => '$change since last time',
              _ => format.date(dateFromEpochDay(latest.day)),
            },
          ),
          const SizedBox(height: Gap.s),
          Sparkline([
            for (final r in readings.take(20).toList().reversed) r.value,
          ]),
        ],
      ),
    );
  }
}

class _SizesCard extends ConsumerWidget {
  const _SizesCard(this.entries);

  final List<MeasurementEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );

    Widget cell(BodyMetric metric) {
      final readings = readingsOf(entries, metric);
      final latest = readings.firstOrNull;
      final change =
          readings.length < 2
              ? null
              : changeText(metric, readings[1].value, latest!.value, format);
      return InkWell(
        onTap: () => context.push(Routes.measurementMetric(metric)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: 6),
          child: MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    metric.label,
                    style: context.textStyles.bodyMedium,
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      latest == null
                          ? '–'
                          : format.bodyMetric(metric, latest.value),
                      style: context.textStyles.titleSmall?.copyWith(
                        color: latest == null ? context.tokens.textMuted : null,
                      ),
                    ),
                    if (change != null) Text(change, style: muted),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final sizes = BodyMetric.values.where((m) => m.isLength).toList();
    final columns = usesLargeText(context) ? 1 : 2;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < sizes.length; i += columns) ...[
            if (i > 0) const Divider(),
            SizedBox(
              height: 52 * MediaQuery.textScalerOf(context).scale(1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cell(sizes[i])),
                  if (columns == 2) ...[
                    const VerticalDivider(width: 1),
                    Expanded(child: cell(sizes[i + 1])),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryCard extends ConsumerWidget {
  const _EntryCard(this.entry);

  final MeasurementEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final values = [
      for (final metric in BodyMetric.values)
        if (entry.values[metric] case final value?)
          '${metric.label} ${format.bodyMetric(metric, value)}',
    ];
    final muted = context.textStyles.bodyMedium?.copyWith(
      color: context.tokens.textMuted,
    );
    return Panel(
      padding: const EdgeInsets.all(Gap.l),
      onTap: () => context.push(Routes.measurementEntry(day: entry.day)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  format.date(dateFromEpochDay(entry.day)),
                  style: context.textStyles.titleSmall,
                ),
                if (values.isNotEmpty)
                  Text(
                    values.join(' · '),
                    style: muted,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (entry.note case final note?)
                  Text(
                    note,
                    style: context.textStyles.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 20, color: context.tokens.textMuted),
        ],
      ),
    );
  }
}
