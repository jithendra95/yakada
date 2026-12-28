import 'dart:math';

import 'package:flutter/material.dart';

import '../../../shared/shared.dart';

/// A small trend line without axes. [values] are oldest first.
class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, this.height = 32});

  final List<double> values;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child:
        values.length < 2
            ? null
            : CustomPaint(
              painter: _SparklinePainter(values, context.tokens.accent),
            ),
  );
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 3.0;
    final low = values.reduce(min);
    final span = values.reduce(max) - low;
    Offset at(int i) => Offset(
      inset + (size.width - 2 * inset) * i / (values.length - 1),
      span == 0
          ? size.height / 2
          : inset + (size.height - 2 * inset) * (1 - (values[i] - low) / span),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(at(values.length - 1), 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values || old.color != color;
}
