import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/domain.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';
import 'body_shapes.dart';

/// Front and back figures. [intensity] maps a muscle to a shade from 0 to 1.
///
/// [Muscle.fullBody] shades every muscle. Cardio and other have no place on the
/// figure.
class BodyMap extends StatelessWidget {
  const BodyMap({super.key, required this.intensity, this.compact = false});

  final Map<Muscle, double> intensity;
  final bool compact;

  /// Scales set counts so that the most trained muscle on the figure gets 1.
  static Map<Muscle, double> scale(Map<Muscle, double> sets) {
    final drawn = {
      for (final MapEntry(:key, :value) in sets.entries)
        if (key != Muscle.cardio && key != Muscle.other && value > 0)
          key: value,
    };
    if (drawn.isEmpty) return const {};
    final most = drawn.values.reduce(max);
    return drawn.map((muscle, value) => MapEntry(muscle, value / most));
  }

  /// The colour of a muscle on the figure. Untrained muscles stay neutral.
  static Color shade(AppTokens tokens, double intensity) {
    final idle = Color.lerp(tokens.outline, tokens.textMuted, 0.12)!;
    if (intensity <= 0) return idle;
    return Color.lerp(idle, tokens.accent, 0.25 + 0.75 * min(1, intensity))!;
  }

  @override
  Widget build(BuildContext context) {
    final height = compact ? 120.0 : 240.0;
    final trained =
        intensity.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final figures = Semantics(
      image: true,
      label:
          trained.isEmpty
              ? 'Body map. No trained muscles.'
              : 'Body map. Most trained first: '
                  '${trained.map((e) => e.key.label).join(', ')}.',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(height * _BodyPainter.aspect, height),
          painter: _BodyPainter(intensity, context.tokens),
        ),
      ),
    );
    return FittedBox(fit: BoxFit.scaleDown, child: figures);
  }
}

class _BodyPainter extends CustomPainter {
  _BodyPainter(this.intensity, this.tokens);

  static const _gap = 12.0;
  static const aspect = (BodyShapes.halfWidth * 4 + _gap) / BodyShapes.height;

  final Map<Muscle, double> intensity;
  final AppTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / BodyShapes.height);
    canvas.translate(BodyShapes.halfWidth, 0);
    _figure(canvas, BodyShapes.front);
    canvas.translate(BodyShapes.halfWidth * 2 + _gap, 0);
    _figure(canvas, BodyShapes.back);
  }

  void _figure(Canvas canvas, Map<Muscle, Path> muscles) {
    final paint = Paint()..isAntiAlias = true;
    canvas.drawPath(BodyShapes.silhouette, paint..color = tokens.raised);
    final everywhere = intensity[Muscle.fullBody] ?? 0;
    for (final MapEntry(key: muscle, value: path) in muscles.entries) {
      paint.color = BodyMap.shade(
        tokens,
        max(intensity[muscle] ?? 0, everywhere),
      );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.tokens != tokens || !mapEquals(old.intensity, intensity);
}
