import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../shared/shared.dart';

/// A small bar chart without axes, for a list of equal charts. Touch or drag
/// to select a bar. The latest bar is red until then.
class MiniBars extends StatelessWidget {
  const MiniBars({
    super.key,
    required this.values,
    required this.limit,
    required this.selected,
    required this.onSelect,
    this.height = 44,
  });

  final List<double> values;

  /// The value at full height. Equal limits make charts comparable.
  final double limit;
  final int? selected;
  final ValueChanged<int> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      void select(Offset position) {
        final i = (position.dx / box.maxWidth * values.length).floor();
        final index = i.clamp(0, values.length - 1);
        if (index != selected) onSelect(index);
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (d) => select(d.localPosition),
        onHorizontalDragUpdate: (d) => select(d.localPosition),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(box.maxWidth, height),
            painter: _BarsPainter(values, limit, selected, context.tokens),
          ),
        ),
      );
    },
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.limit, this.selected, this.tokens);

  final List<double> values;
  final double limit;
  final int? selected;
  final AppTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    final width = min(24.0, max(1.0, slot - max(2, slot * 0.3)));
    final paint = Paint();
    for (final (i, value) in values.indexed) {
      final x = slot * (i + 0.5) - width / 2;
      if (value > 0 && limit > 0) {
        final h = max(2.0, (size.height - 1) * value / limit);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(x, size.height - 1 - h, width, h),
            topLeft: Radius.circular(min(4, width / 2)),
            topRight: Radius.circular(min(4, width / 2)),
          ),
          paint
            ..color =
                i == (selected ?? values.length - 1)
                    ? tokens.accent
                    : tokens.chartIdle,
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(0, size.height - 1, size.width, 1),
      paint..color = tokens.outline,
    );
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      !listEquals(old.values, values) ||
      old.limit != limit ||
      old.selected != selected ||
      old.tokens != tokens;
}
