import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/exercise_providers.dart';
import '../application/metric_axis.dart';

class ExerciseSummaryTab extends ConsumerWidget {
  const ExerciseSummaryTab({super.key, required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(exerciseHistoryProvider(exercise.id));
    final note = exercise.pinnedNote;
    return switch (history) {
      AsyncValue(:final value?) => ListView(
        padding: const EdgeInsets.only(bottom: Gap.xl),
        children: [
          ExerciseHero(exercise, aspectRatio: 2.1),
          if (note != null) ...[
            Panel(
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.push_pin_outlined,
                    size: 18,
                    color: context.tokens.textMuted,
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(child: Text(note)),
                ],
              ),
            ),
          ],
          if (value.sessions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Gap.xl),
              child: EmptyState(
                icon: Icons.show_chart,
                title: 'No sets logged yet',
                message:
                    'Do this exercise in a workout to see your progress and '
                    'records here.',
              ),
            )
          else ...[
            const SizedBox(height: Gap.s),
            _ChartCard(exercise: exercise),
            const SizedBox(height: Gap.s),
            _RecordsCard(exercise: exercise),
            _SetRecordsCard(exercise: exercise),
          ],
        ],
      ),
      AsyncError() => ErrorRetry(
        onRetry: () => ref.invalidate(exerciseHistoryProvider(exercise.id)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _ChartCard extends ConsumerStatefulWidget {
  const _ChartCard({required this.exercise});

  final Exercise exercise;

  @override
  ConsumerState<_ChartCard> createState() => _ChartCardState();
}

class _ChartCardState extends ConsumerState<_ChartCard> {
  late var _metric = widget.exercise.type.metrics.first;
  var _range = ChartRange.threeMonths;

  /// The tapped point. Null shows the best one.
  ChartPoint? _selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final format = ref.watch(formattersProvider);
    final series = ref.watch(
      exerciseSeriesProvider((
        id: widget.exercise.id,
        metric: _metric,
        range: _range,
      )),
    );
    final canonical = series.valueOrNull ?? const <ChartPoint>[];
    final axis = MetricAxis.of(_metric, format, canonical.map((p) => p.value));
    final points = axis.points(canonical);
    final selected = points.contains(_selected) ? _selected : null;
    final shown = selected ?? _best(points);

    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilterChipRow(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l),
            options: widget.exercise.type.metrics,
            selected: _metric,
            labelOf: (m) => m.label,
            onSelected:
                (m) => setState(() {
                  _metric = m;
                  _selected = null;
                }),
          ),
          const SizedBox(height: Gap.m),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          shown == null ? '–' : axis.formatFull(shown.value),
                          style: context.textStyles.headlineSmall,
                        ),
                        Text(
                          shown == null
                              ? 'No sessions in this period'
                              : '${selected == null ? 'Best · ' : ''}'
                                  '${format.date(shown.date)}',
                          style: context.textStyles.bodySmall?.copyWith(
                            color: t.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (shown?.workoutId case final id?)
                    TextButton(
                      onPressed: () => context.push(Routes.workoutDetail(id)),
                      child: const Text('Open workout'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Gap.s),
          Padding(
            padding: const EdgeInsets.only(right: Gap.l),
            child:
                series.hasError
                    ? SizedBox(
                      height: 180,
                      child: ErrorRetry(
                        onRetry: () => ref.invalidate(exerciseSeriesProvider),
                      ),
                    )
                    : SimpleLineChart(
                      points: points,
                      formatter: axis.format,
                      height: 180,
                      onTap: (p) => setState(() => _selected = p),
                    ),
          ),
          const SizedBox(height: Gap.m),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.l),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ChartRange>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  side: BorderSide(color: t.outline),
                ),
                segments: [
                  for (final r in ChartRange.values)
                    ButtonSegment(
                      value: r,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(r.label),
                      ),
                    ),
                ],
                selected: {_range},
                onSelectionChanged:
                    (v) => setState(() {
                      _range = v.single;
                      _selected = null;
                    }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ChartPoint? _best(List<ChartPoint> points) {
    if (points.isEmpty) return null;
    final lowerIsBetter = _metric == ExerciseMetric.bestPace;
    return points.reduce(
      (a, b) => (lowerIsBetter ? b.value < a.value : b.value > a.value) ? b : a,
    );
  }
}

class _RecordsCard extends ConsumerWidget {
  const _RecordsCard({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records =
        ref.watch(exerciseRecordsProvider(exercise.id)).valueOrNull ??
        const <PersonalRecord>[];
    if (records.isEmpty) return const SizedBox.shrink();
    final format = ref.watch(formattersProvider);
    return _TableCard(
      title: 'Personal records',
      rows: [
        for (final r in records)
          _TableRow(
            leading: Row(
              children: [
                Icon(
                  Icons.military_tech,
                  size: 18,
                  color: context.tokens.accentText,
                ),
                const SizedBox(width: Gap.s),
                Expanded(child: Text(r.kind.label)),
              ],
            ),
            value: format.record(r.kind, r.value),
            date: format.date(r.achievedAt),
            onTap: () => context.push(Routes.workoutDetail(r.workoutId)),
          ),
      ],
    );
  }
}

class _SetRecordsCard extends ConsumerWidget {
  const _SetRecordsCard({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = ref.watch(setRecordsProvider(exercise.id)).valueOrNull;
    if (best == null || best.isEmpty) return const SizedBox.shrink();
    final format = ref.watch(formattersProvider);
    final sign = exercise.type == ExerciseType.weightedBodyweight ? '+' : '';
    return _TableCard(
      title: 'Best weight per rep count',
      rows: [
        for (final row in best)
          _TableRow(
            leading: Text(row.reps == 1 ? '1 rep' : '${row.reps} reps'),
            value: '$sign${format.weight(row.weightKg)}',
            date: format.date(row.date),
            onTap: () => context.push(Routes.workoutDetail(row.workoutId)),
          ),
      ],
    );
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.s),
    child: Panel(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title,
            padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.xs),
          ),
          ...rows,
        ],
      ),
    ),
  );
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.leading,
    required this.value,
    required this.date,
    required this.onTap,
  });

  final Widget leading;
  final String value;
  final String date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.l),
        child: Row(
          children: [
            Expanded(child: leading),
            Text(value, style: context.textStyles.titleSmall),
            SizedBox(
              width: 96,
              child: Text(
                date,
                textAlign: TextAlign.right,
                style: context.textStyles.bodySmall?.copyWith(
                  color: context.tokens.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
