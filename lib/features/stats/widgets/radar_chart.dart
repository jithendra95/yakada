import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../shared/shared.dart';
import '../application/muscle_groups.dart';

/// The share of each muscle region now, on top of the period before.
class ShareRadar extends StatelessWidget {
  const ShareRadar({
    super.key,
    required this.current,
    this.previous,
    this.height = 260,
  });

  /// Shares from 0 to 1.
  final Map<MuscleGroup, double> current;
  final Map<MuscleGroup, double>? previous;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label:
        'Radar chart. ${MuscleGroup.values.map((g) => '${g.label}: ${_percent(current[g])}').join(', ')}.',
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _RadarPainter(
          current: [for (final g in MuscleGroup.values) current[g] ?? 0],
          previous:
              previous == null
                  ? null
                  : [for (final g in MuscleGroup.values) previous![g] ?? 0],
          tokens: context.tokens,
          labelStyle: context.textStyles.labelMedium!.copyWith(
            color: context.tokens.text,
          ),
          scaleStyle: context.textStyles.labelSmall!.copyWith(
            color: context.tokens.textMuted,
          ),
        ),
      ),
    ),
  );

  static String _percent(double? share) => '${((share ?? 0) * 100).round()}%';
}

class _RadarPainter extends CustomPainter {
  _RadarPainter({
    required this.current,
    required this.previous,
    required this.tokens,
    required this.labelStyle,
    required this.scaleStyle,
  });

  final List<double> current;
  final List<double>? previous;
  final AppTokens tokens;
  final TextStyle labelStyle;
  final TextStyle scaleStyle;

  static const _rings = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final n = current.length;
    final centre = size.center(Offset.zero);
    final radius = min(size.height / 2 - 24, size.width / 2 - 72);
    final highest = [...current, ...?previous].reduce(max);
    // Rings on multiples of 5 percent.
    final step = max(0.05, (highest / _rings * 20 - 1e-9).ceil() / 20);
    final limit = step * _rings;

    Offset at(int i, double fraction) {
      final angle = -pi / 2 + 2 * pi * i / n;
      return centre + Offset(cos(angle), sin(angle)) * radius * fraction;
    }

    Path shape(double Function(int) fraction) =>
        Path()
          ..addPolygon([for (var i = 0; i < n; i++) at(i, fraction(i))], true);

    final grid =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = tokens.outline;
    for (var ring = 1; ring <= _rings; ring++) {
      canvas.drawPath(shape((_) => ring / _rings), grid);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(centre, at(i, 1), grid);
    }

    void series(List<double> values, Color color, double fill) {
      final path = shape((i) => values[i] / limit);
      canvas
        ..drawPath(path, Paint()..color = color.withValues(alpha: fill))
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..color = color,
        );
    }

    if (previous case final before? when before.any((v) => v > 0)) {
      series(before, tokens.textMuted, 0.08);
    }
    if (current.any((v) => v > 0)) {
      series(current, tokens.accent, 0.18);
      for (var i = 0; i < n; i++) {
        final point = at(i, current[i] / limit);
        canvas
          ..drawCircle(point, 5, Paint()..color = tokens.surface)
          ..drawCircle(point, 3.5, Paint()..color = tokens.accent);
      }
    }

    for (var i = 0; i < n; i++) {
      final text = _layout(MuscleGroup.values[i].label, labelStyle);
      final anchor = at(i, 1 + 10 / radius);
      final direction = anchor - centre;
      final dx =
          direction.dx.abs() < 1
              ? -text.width / 2
              : direction.dx > 0
              ? 0.0
              : -text.width;
      final dy =
          direction.dx.abs() < 1
              ? (direction.dy < 0 ? -text.height + 4 : -4.0)
              : -text.height / 2;
      text.paint(canvas, anchor + Offset(dx, dy));
    }
    // The scale: the value of the outer ring.
    _layout(
      '${(limit * 100).round()}%',
      scaleStyle,
    ).paint(canvas, at(0, 1) + const Offset(8, -6));
  }

  TextPainter _layout(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_RadarPainter old) =>
      !listEquals(old.current, current) ||
      !listEquals(old.previous, previous) ||
      old.tokens != tokens ||
      old.labelStyle != labelStyle;
}

/// Names the two series of a comparison.
class PeriodLegend extends StatelessWidget {
  const PeriodLegend({
    super.key,
    required this.current,
    required this.previous,
  });

  final String current;
  final String previous;

  @override
  Widget build(BuildContext context) {
    Widget entry(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: context.textStyles.bodySmall?.copyWith(
            color: context.tokens.textMuted,
          ),
        ),
      ],
    );
    return Wrap(
      spacing: Gap.l,
      runSpacing: Gap.xs,
      alignment: WrapAlignment.center,
      children: [
        entry(context.tokens.accent, current),
        entry(context.tokens.textMuted, previous),
      ],
    );
  }
}
