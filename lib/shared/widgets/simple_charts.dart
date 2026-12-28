import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/stats.dart';
import '../format/formatters.dart';
import '../theme/app_tokens.dart';
import '../theme/motion.dart';

/// A round axis range with about [ticks] steps that covers both values.
({double min, double max, double step}) niceScale(
  double low,
  double high, {
  int ticks = 4,
}) {
  if (high <= low) {
    final pad = low == 0 ? 1.0 : low.abs() * 0.1;
    return niceScale(low == 0 ? 0 : low - pad, high + pad, ticks: ticks);
  }
  final raw = (high - low) / ticks;
  final magnitude = pow(10, (log(raw) / ln10).floor()).toDouble();
  final step = [
    1,
    2,
    2.5,
    5,
    10,
  ].map((f) => f * magnitude).firstWhere((s) => s >= raw * (1 - 1e-9));
  return (
    min: (low / step).floor() * step,
    max: (high / step).ceil() * step,
    step: step,
  );
}

FlTitlesData _titles(
  BuildContext context, {
  required double step,
  required String Function(double) formatter,
  AxisTitles bottom = const AxisTitles(),
}) => FlTitlesData(
  topTitles: const AxisTitles(),
  rightTitles: const AxisTitles(),
  bottomTitles: bottom,
  leftTitles: AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 60,
      interval: step,
      getTitlesWidget:
          (value, meta) => SideTitleWidget(
            meta: meta,
            child: SizedBox(
              width: 52,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(formatter(value), style: _axisStyle(context)),
              ),
            ),
          ),
    ),
  ),
);

TextStyle? _axisStyle(BuildContext context) =>
    context.textStyles.labelSmall?.copyWith(color: context.tokens.textMuted);

FlGridData _grid(BuildContext context, double step) => FlGridData(
  drawVerticalLine: false,
  horizontalInterval: step,
  getDrawingHorizontalLine:
      (_) => FlLine(color: context.tokens.outline, strokeWidth: 1),
);

class _NoData extends StatelessWidget {
  const _NoData(this.height);

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Center(
      child: Text(
        'No data yet',
        style: context.textStyles.bodySmall?.copyWith(
          color: context.tokens.textMuted,
        ),
      ),
    ),
  );
}

/// Lets a chart rise from its base on first show, and again if its number of
/// points changes. With the same number, each point moves to its new value.
class _Rise extends StatefulWidget {
  const _Rise({required this.count, required this.builder});

  final int count;

  /// Gets the height from 0 to 1, and the time to move to other values.
  final Widget Function(double height, Duration move) builder;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final _controller = AnimationController(vsync: this);
  bool _isStarted = false;

  /// Otherwise a chart that scrolls back into view rises again.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isStarted) return;
    _isStarted = true;
    _run();
  }

  @override
  void didUpdateWidget(_Rise old) {
    super.didUpdateWidget(old);
    if (widget.count != old.count) _run();
  }

  void _run() {
    final duration = context.motion(Motion.values);
    if (duration == Duration.zero) {
      _controller.value = 1;
      return;
    }
    _controller
      ..value = 0
      ..animateTo(1, duration: duration, curve: Motion.curve);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final move = context.motion(Motion.values);
    return AnimatedBuilder(
      animation: _controller,
      builder:
          (_, _) => widget.builder(
            _controller.value,
            _controller.isCompleted ? move : Duration.zero,
          ),
    );
  }
}

/// One series over time. Touch a point to see its value and date.
class SimpleLineChart extends ConsumerWidget {
  const SimpleLineChart({
    super.key,
    required this.points,
    required this.formatter,
    this.onTap,
    this.height = 200,
  });

  /// Oldest first.
  final List<ChartPoint> points;
  final String Function(double value) formatter;
  final ValueChanged<ChartPoint>? onTap;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (points.isEmpty) return _NoData(height);
    final tokens = context.tokens;
    final format = ref.watch(formattersProvider);
    final values = points.map((p) => p.value);
    final scale = niceScale(values.reduce(min), values.reduce(max));
    List<FlSpot> spotsAt(double height) => [
      for (final p in points)
        FlSpot(
          p.date.millisecondsSinceEpoch.toDouble(),
          scale.min + (p.value - scale.min) * height,
        ),
    ];
    final first = points.first.date.millisecondsSinceEpoch.toDouble();
    final last = points.last.date.millisecondsSinceEpoch.toDouble();
    final isSingle = first == last;
    const day = Duration.millisecondsPerDay;

    return Semantics(
      label:
          'Line chart with ${points.length} points. Latest value: '
          '${formatter(points.last.value)} on ${format.date(points.last.date)}.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: height,
            child: _Rise(
              count: points.length,
              builder: (height, move) {
                final spots = spotsAt(height);
                return LineChart(
                  duration: move,
                  curve: Motion.curve,
                  LineChartData(
                    minX: isSingle ? first - day : first,
                    maxX: isSingle ? last + day : last,
                    minY: scale.min,
                    maxY: scale.max,
                    gridData: _grid(context, scale.step),
                    borderData: FlBorderData(show: false),
                    titlesData: _titles(
                      context,
                      step: scale.step,
                      formatter: formatter,
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        color: tokens.accent,
                        barWidth: 2,
                        isStrokeCapRound: true,
                        isStrokeJoinRound: true,
                        belowBarData: BarAreaData(
                          show: true,
                          color: tokens.accent.withValues(alpha: 0.1),
                        ),
                        dotData: FlDotData(
                          // Many dots hide the line, so then mark the last one only.
                          checkToShowDot:
                              (spot, _) =>
                                  points.length <= 20 || spot == spots.last,
                          getDotPainter:
                              (_, _, _, _) => FlDotCirclePainter(
                                radius: 3.5,
                                color: tokens.accent,
                                strokeWidth: 2,
                                strokeColor: tokens.surface,
                              ),
                        ),
                      ),
                    ],
                    lineTouchData: LineTouchData(
                      enabled: height == 1,
                      touchSpotThreshold: 24,
                      touchCallback: (event, response) {
                        final spot = response?.lineBarSpots?.firstOrNull;
                        if (event is FlTapUpEvent && spot != null) {
                          onTap?.call(points[spot.spotIndex]);
                        }
                      },
                      touchTooltipData: LineTouchTooltipData(
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipColor: (_) => tokens.ink,
                        getTooltipItems:
                            (touched) => [
                              for (final spot in touched)
                                LineTooltipItem(
                                  formatter(spot.y),
                                  context.textStyles.titleSmall!.copyWith(
                                    color: tokens.onInk,
                                  ),
                                  children: [
                                    TextSpan(
                                      text:
                                          '\n${format.date(points[spot.spotIndex].date)}',
                                      style: context.textStyles.labelSmall!
                                          .copyWith(color: tokens.onInk),
                                    ),
                                  ],
                                ),
                            ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: Gap.xs),
          Padding(
            padding: const EdgeInsets.only(left: 60),
            child: Row(
              mainAxisAlignment:
                  isSingle
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  format.date(points.first.date),
                  style: _axisStyle(context),
                ),
                if (!isSingle)
                  Text(
                    format.date(points.last.date),
                    style: _axisStyle(context),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef BarDatum = ({String label, double value});

/// One series over categories or time buckets. Touch a bar to see its value.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.bars,
    required this.formatter,
    this.onTap,
    this.highlightedIndex,
    this.height = 160,
  });

  final List<BarDatum> bars;
  final String Function(double value) formatter;
  final ValueChanged<int>? onTap;

  /// Turns all other bars grey.
  final int? highlightedIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty || bars.every((b) => b.value == 0)) return _NoData(height);
    final tokens = context.tokens;
    final scale = niceScale(0, bars.map((b) => b.value).reduce(max));

    return Semantics(
      label:
          'Bar chart. '
          '${bars.map((b) => '${b.label}: ${formatter(b.value)}').join(', ')}.',
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = max(1.0, (box.maxWidth - 60) / bars.length);
            final labelEvery = max(
              1,
              (MediaQuery.textScalerOf(context).scale(44) / slot).ceil(),
            );
            return _Rise(
              count: bars.length,
              builder:
                  (height, move) => BarChart(
                    duration: move,
                    curve: Motion.curve,
                    BarChartData(
                      minY: 0,
                      maxY: scale.max,
                      alignment: BarChartAlignment.spaceAround,
                      gridData: _grid(context, scale.step),
                      borderData: FlBorderData(show: false),
                      titlesData: _titles(
                        context,
                        step: scale.step,
                        formatter: formatter,
                        bottom: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 24,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              // Counts from the end, so the latest bar has a label.
                              if ((bars.length - 1 - i) % labelEvery != 0) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                meta: meta,
                                child: Text(
                                  bars[i].label,
                                  style: _axisStyle(context),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (final (i, bar) in bars.indexed)
                          BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: bar.value * height,
                                width: min(
                                  24,
                                  max(1, slot - max(2, slot * 0.35)),
                                ),
                                color:
                                    highlightedIndex == null ||
                                            highlightedIndex == i
                                        ? tokens.accent
                                        : tokens.chartIdle,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ],
                          ),
                      ],
                      barTouchData: BarTouchData(
                        enabled: height == 1,
                        touchExtraThreshold: const EdgeInsets.symmetric(
                          horizontal: Gap.s,
                        ),
                        touchCallback: (event, response) {
                          final spot = response?.spot;
                          if (event is FlTapUpEvent && spot != null) {
                            onTap?.call(spot.touchedBarGroupIndex);
                          }
                        },
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipColor: (_) => tokens.ink,
                          getTooltipItem:
                              (_, index, rod, _) => BarTooltipItem(
                                formatter(rod.toY),
                                context.textStyles.titleSmall!.copyWith(
                                  color: tokens.onInk,
                                ),
                                children: [
                                  TextSpan(
                                    text: '\n${bars[index].label}',
                                    style: context.textStyles.labelSmall!
                                        .copyWith(color: tokens.onInk),
                                  ),
                                ],
                              ),
                        ),
                      ),
                    ),
                  ),
            );
          },
        ),
      ),
    );
  }
}
