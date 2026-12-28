import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/epoch_day.dart';
import '../../../core/haptics.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';
import '../application/stats_providers.dart';
import '../widgets/held_async.dart';
import '../widgets/meter_row.dart';
import '../widgets/mini_bars.dart';

/// One small chart per muscle, all on the same scale.
class MuscleSetsScreen extends ConsumerStatefulWidget {
  const MuscleSetsScreen({super.key});

  @override
  ConsumerState<MuscleSetsScreen> createState() => _MuscleSetsScreenState();
}

class _MuscleSetsScreenState extends ConsumerState<MuscleSetsScreen> {
  static const _automatic = 6;

  StatsRange _range = StatsRange.months3;
  StatsBucket _bucket = StatsBucket.week;

  /// Null shows the most trained muscles.
  Set<Muscle>? _muscles;

  /// Start day of the bucket that the user touched.
  int? _selected;

  Future<void> _choose(Map<Muscle, double> totals) async {
    final result = await showModalBottomSheet<Set<Muscle>>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder:
          (_) => _MuscleSheet(
            initial: _muscles ?? _top(totals).toSet(),
            totals: totals,
          ),
    );
    if (result != null) {
      setState(() => _muscles = result.isEmpty ? null : result);
    }
  }

  List<Muscle> _top(Map<Muscle, double> totals) => [
    for (final e in rankMuscles(totals).take(_automatic)) e.key,
  ];

  @override
  Widget build(BuildContext context) {
    final provider = muscleSeriesProvider((range: _range, bucket: _bucket));
    return Scaffold(
      appBar: AppBar(title: const Text('Sets per muscle')),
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
                onSelected:
                    (r) => setState(() {
                      _range = r;
                      _selected = null;
                    }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, 0),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: StatsBucket.week,
                        label: Text('Week'),
                      ),
                      ButtonSegment(
                        value: StatsBucket.month,
                        label: Text('Month'),
                      ),
                      ButtonSegment(
                        value: StatsBucket.year,
                        label: Text('Year'),
                      ),
                    ],
                    selected: {_bucket},
                    onSelectionChanged:
                        (s) => setState(() {
                          _bucket = s.single;
                          _selected = null;
                        }),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: HeldAsync(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              builder: _list,
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(MuscleSeries series) {
    final totals = series.sets.map(
      (m, values) => MapEntry(m, values.fold(0.0, (a, b) => a + b)),
    );
    if (totals.values.every((v) => v == 0)) {
      return const EmptyState(
        icon: Icons.bar_chart,
        title: 'No sets in this period',
        message: 'Finish a workout or choose a longer period.',
      );
    }
    final format = ref.watch(formattersProvider);
    final chosen = _muscles;
    final muscles =
        chosen == null
            ? _top(totals)
            : (chosen.toList()..sort((a, b) {
              final order = (totals[b] ?? 0).compareTo(totals[a] ?? 0);
              return order != 0 ? order : a.index.compareTo(b.index);
            }));
    final highest = [
      for (final m in muscles) ...?series.sets[m],
    ].fold(1.0, max);
    final starts = series.bucketStarts;
    final found = _selected == null ? -1 : starts.indexOf(_selected!);
    final index = found < 0 ? null : found;
    String bucketName(int start) {
      final date = dateFromEpochDay(start);
      return switch (_bucket) {
        StatsBucket.week => 'Week of ${format.date(date)}',
        StatsBucket.month => format.month(date),
        StatsBucket.year => '${date.year}',
      };
    }

    final muted = context.textStyles.bodySmall?.copyWith(
      color: context.tokens.textMuted,
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Gap.l, right: Gap.s),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  index == null
                      ? 'Average per ${_bucket.name}. Touch a bar for details.'
                      : bucketName(starts[index]),
                  style: index == null ? muted : context.textStyles.titleSmall,
                ),
              ),
              if (index != null)
                TextButton(
                  onPressed: () => setState(() => _selected = null),
                  child: const Text('Clear'),
                ),
              TextButton.icon(
                onPressed: () => _choose(totals),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Muscles'),
              ),
            ],
          ),
        ),
        for (final muscle in muscles)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: _MuscleCard(
              muscle: muscle,
              values: series.sets[muscle] ?? List.filled(starts.length, 0),
              limit: highest,
              selected: index,
              onSelect: (i) {
                Haptics.selection();
                setState(() => _selected = starts[i]);
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(bucketName(starts.first), style: muted),
                  if (starts.length > 1)
                    Text(bucketName(starts.last), style: muted),
                ],
              ),
              const SizedBox(height: Gap.m),
              Text(
                'Each set counts 1 for the main muscle and 0.5 for each secondary '
                'muscle. All charts use the same scale.',
                style: muted,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MuscleCard extends StatelessWidget {
  const _MuscleCard({
    required this.muscle,
    required this.values,
    required this.limit,
    required this.selected,
    required this.onSelect,
  });

  final Muscle muscle;
  final List<double> values;
  final double limit;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final total = values.fold(0.0, (a, b) => a + b);
    final shown = selected == null ? total / values.length : values[selected!];
    String text(double v) => formatDecimal(v, maxDecimals: 1);
    return Panel(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.l),
      child: Column(
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    muscle.label,
                    style: context.textStyles.titleSmall,
                  ),
                ),
                Text(
                  '${text(total)} total',
                  style: context.textStyles.bodySmall?.copyWith(
                    color: context.tokens.textMuted,
                  ),
                ),
                SizedBox(
                  width: scaledWidth(context, 64),
                  child: Text(
                    text(shown),
                    textAlign: TextAlign.right,
                    style: context.textStyles.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.xs),
          MiniBars(
            values: values,
            limit: limit,
            selected: selected,
            onSelect: onSelect,
          ),
        ],
      ),
    );
  }
}

class _MuscleSheet extends StatefulWidget {
  const _MuscleSheet({required this.initial, required this.totals});

  final Set<Muscle> initial;
  final Map<Muscle, double> totals;

  @override
  State<_MuscleSheet> createState() => _MuscleSheetState();
}

class _MuscleSheetState extends State<_MuscleSheet> {
  late final Set<Muscle> _chosen = {...widget.initial};

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose muscles', style: context.textStyles.titleMedium),
          const SizedBox(height: Gap.m),
          Flexible(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: Gap.s,
                children: [
                  for (final muscle in Muscle.values)
                    FilterChip(
                      label: Text(muscle.label),
                      labelStyle: context.textStyles.labelLarge?.copyWith(
                        color:
                            _chosen.contains(muscle)
                                ? context.tokens.onAccent
                                : (widget.totals[muscle] ?? 0) > 0
                                ? context.tokens.text
                                : context.tokens.textMuted,
                      ),
                      selected: _chosen.contains(muscle),
                      onSelected:
                          (on) => setState(
                            () =>
                                on
                                    ? _chosen.add(muscle)
                                    : _chosen.remove(muscle),
                          ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Gap.l),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, <Muscle>{}),
                  child: const Text('Most trained'),
                ),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: FilledButton(
                  onPressed:
                      _chosen.isEmpty
                          ? null
                          : () => Navigator.pop(context, _chosen),
                  child: const Text('Show'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
