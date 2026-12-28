import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../../domain/models/enums.dart';
import '../theme/app_tokens.dart';
import 'figure.dart';

class FigureColors {
  const FigureColors({
    required this.background,
    required this.body,
    required this.farBody,
    required this.muscle,
    required this.weight,
    required this.frame,
  });

  factory FigureColors.of(AppTokens t, Color background) => FigureColors(
    background: background,
    body: Color.lerp(t.textMuted, background, 0.12)!,
    farBody: Color.lerp(t.textMuted, background, 0.5)!,
    muscle: t.accent,
    weight: t.text,
    frame: Color.lerp(t.textMuted, background, 0.68)!,
  );

  final Color background, body, farBody, muscle, weight, frame;

  @override
  bool operator ==(Object other) =>
      other is FigureColors &&
      other.background == background &&
      other.body == body &&
      other.farBody == farBody &&
      other.muscle == muscle &&
      other.weight == weight &&
      other.frame == frame;

  @override
  int get hashCode =>
      Object.hash(background, body, farBody, muscle, weight, frame);
}

/// The part of the world that every moment of [demo] needs, so the camera never
/// moves.
Rect demoBounds(Demo demo) {
  var box = Rect.fromCircle(center: demo.at(0).hip, radius: 1);
  void add(Offset p, double r) =>
      box = box.expandToInclude(Rect.fromCircle(center: p, radius: r));
  // Limbs swing outside their end positions, so look between them too.
  final count = demo.poses.length;
  final steps = [
    for (var i = 0; i < count; i++)
      for (final t in const [0.0, 0.25, 0.5, 0.75])
        demo.between(i, (i + 1) % count, t),
  ];
  for (final s in steps) {
    add(s.head, 7);
    add(s.hip, 8);
    for (final l in [s.arm, s.farArm, s.leg, s.farLeg]) {
      add(l.joint, 4);
      add(l.end, 4);
    }
    add(s.toe, 2);
    add(s.farToe, 2);
    for (final g in demo.gear) {
      for (final p in g.extents(s)) {
        add(p, 1);
      }
    }
  }
  if (demo.floor) add(Offset(box.center.dx, 0), 1);
  // Small poses must not look like close-ups.
  return Rect.fromCenter(
    center: box.center,
    width: math.max(box.width, 70),
    height: math.max(box.height, 70),
  );
}

class FigurePainter extends CustomPainter {
  FigurePainter({
    required this.demo,
    required this.bounds,
    required this.muscle,
    required this.colors,
    required this.skeleton,
    this.pose = 0,
    super.repaint,
  });

  final Demo demo;
  final Rect bounds;
  final Muscle muscle;
  final FigureColors colors;

  /// The moment to paint. A callback, so a tick repaints without a rebuild.
  final Skeleton Function() skeleton;

  /// Repaints when a still demo moves to another pose.
  final int pose;

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.demo != demo ||
      old.pose != pose ||
      old.muscle != muscle ||
      old.colors != colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = skeleton();
    final scale = math.min(
      size.width * 0.9 / bounds.width,
      size.height * 0.9 / bounds.height,
    );
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale, -scale)
      ..translate(-bounds.center.dx, -bounds.center.dy);

    if (demo.floor) {
      canvas.drawRect(
        Rect.fromLTRB(
          bounds.center.dx - size.width / scale,
          -1.2,
          bounds.center.dx + size.width / scale,
          0,
        ),
        Paint()..color = colors.frame.withValues(alpha: 0.6),
      );
    }
    for (final g in demo.gear) {
      if (!g.isInFront) _gear(canvas, g, s);
    }
    s.isFront ? _frontBody(canvas, s) : _sideBody(canvas, s);
    for (final g in demo.gear) {
      if (g.isInFront) _gear(canvas, g, s);
    }
    canvas.restore();
  }

  // Body

  void _shape(Canvas canvas, Path path, Color color) {
    // The outline in the background colour separates overlapping parts.
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = colors.background
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.6,
      )
      ..drawPath(path, Paint()..color = color);
  }

  /// Tints the part of [path] that [patch] covers.
  void _tint(Canvas canvas, Path path, Path patch) => canvas.drawPath(
    Path.combine(PathOperation.intersect, path, patch),
    Paint()..color = colors.muscle,
  );

  void _leg(Canvas canvas, LimbPoints l, Offset toe, Color color, bool near) {
    final foot = _taper(l.end, 2.7, toe, 1.8);
    final shin = _taper(l.joint, 4.2, l.end, 2.5);
    final thigh = _taper(l.root, 6.6, l.joint, 4.3);
    _shape(canvas, foot, color);
    _shape(canvas, shin, color);
    if (near && muscle == Muscle.calves) {
      final n = _ccw(l.joint - l.end);
      final mid = Offset.lerp(l.joint, l.end, 0.32)!;
      _tint(
        canvas,
        shin,
        demo.isFront
              ? _taper(l.joint, 4, Offset.lerp(l.joint, l.end, 0.6)!, 3)
              : Path()
          ..addOval(Rect.fromCircle(center: mid + n * 2.6, radius: 6)),
      );
    }
    _shape(canvas, thigh, color);
    if (!near) return;
    // Counter-clockwise from "up the leg" is the back of the thigh.
    final n = _ccw(l.root - l.joint);
    final a = Offset.lerp(l.root, l.joint, 0.16)!;
    final b = Offset.lerp(l.root, l.joint, 0.86)!;
    final inner = demo.isFront ? (l.root.dx >= hipX ? n : -n) : n;
    final shift = switch (muscle) {
      Muscle.quadriceps => demo.isFront ? Offset.zero : -n * 3.2,
      Muscle.hamstrings => n * 3.4,
      Muscle.adductors => inner * (demo.isFront ? 3 : 0.5),
      Muscle.abductors => -inner * (demo.isFront ? 3 : 0),
      _ => null,
    };
    if (shift == null) return;
    _tint(canvas, thigh, _taper(a + shift, 4, b + shift, 2.6));
  }

  double hipX = 0;

  void _arm(Canvas canvas, LimbPoints l, Offset wrist, Color color, bool near) {
    final upper = _taper(l.root, 4.6, l.joint, 3.3);
    final lower = _taper(l.joint, 3.4, wrist, 2.3);
    _shape(canvas, upper, color);
    if (near) {
      final n = _ccw(l.root - l.joint);
      final a = Offset.lerp(l.root, l.joint, 0.3)!;
      final b = Offset.lerp(l.root, l.joint, 0.88)!;
      if (muscle == Muscle.biceps) {
        final f = demo.isFront ? Offset.zero : -n * 1.7;
        _tint(canvas, upper, _taper(a + f, 2.9, b + f, 2.2));
      } else if (muscle == Muscle.triceps) {
        final f = demo.isFront ? Offset.zero : n * 1.7;
        _tint(canvas, upper, _taper(a + f, 2.9, b + f, 2.2));
      } else if (muscle == Muscle.shoulders) {
        _tint(
          canvas,
          upper,
          Path()..addOval(Rect.fromCircle(center: l.root, radius: 6)),
        );
      }
    }
    _shape(canvas, lower, color);
    if (near && muscle == Muscle.forearms) {
      _tint(
        canvas,
        lower,
        _taper(l.joint, 3, Offset.lerp(l.joint, wrist, 0.7)!, 2),
      );
    }
    _shape(canvas, _taper(wrist, 2.4, l.end, 2.8), color);
  }

  void _head(Canvas canvas, Skeleton s, Color color) {
    final neck = _taper(s.neck - s.up * 2, 3.6, s.head, 3);
    _shape(canvas, neck, color);
    if (muscle == Muscle.neck) _tint(canvas, neck, neck);
    final d = s.head - s.neck;
    canvas
      ..save()
      ..translate(s.head.dx, s.head.dy)
      ..rotate(math.atan2(d.dy, d.dx) - math.pi / 2);
    final skull = Path();
    if (demo.isFront) {
      skull.addOval(const Rect.fromLTRB(-5, -6.2, 5, 6.6));
    } else {
      // The skull, and a jaw that shows where the face is.
      skull
        ..addOval(const Rect.fromLTRB(-6, -4.4, 5.6, 6.8))
        ..addPath(
          _taper(const Offset(2.2, 1), 4.2, const Offset(3.4, -4), 2.2),
          Offset.zero,
        );
    }
    _shape(canvas, skull, color);
    canvas.restore();
  }

  void _sideBody(Canvas canvas, Skeleton s) {
    hipX = s.hip.dx;
    _arm(canvas, s.farArm, s.farWrist, colors.farBody, false);
    _leg(canvas, s.farLeg, s.farToe, colors.farBody, false);
    _head(canvas, s, colors.body);
    final up = s.up, f = s.forward;
    final len = (s.neck - s.hip).distance;
    Offset at(double along, double out) => s.hip + up * (len * along) + f * out;
    final torso = Path.combine(
      PathOperation.union,
      Path.combine(
        PathOperation.union,
        _taper(at(0.02, -0.4), 6.8, at(0.42, 0.2), 6.2),
        _taper(at(0.42, 0.2), 6.2, at(0.8, 0.6), 7.8),
      ),
      _taper(at(0.8, 0.6), 7.4, at(0.97, 0), 4.8),
    );
    _shape(canvas, torso, colors.body);
    final patch = switch (muscle) {
      Muscle.chest => _taper(at(0.86, 7), 3.6, at(0.64, 7), 4),
      Muscle.abdominals => _taper(at(0.5, 6), 3, at(0.1, 6), 3.2),
      Muscle.upperBack => _taper(at(0.95, -6), 4, at(0.6, -7), 4),
      Muscle.lats => _taper(at(0.78, -5), 4.4, at(0.36, -6.5), 3),
      Muscle.traps => _taper(at(1.05, -3), 4.4, at(0.78, -7), 3),
      Muscle.lowerBack => _taper(at(0.44, -6.2), 3.2, at(0.12, -6.6), 3.4),
      _ => null,
    };
    if (patch != null) _tint(canvas, torso, patch);
    _leg(canvas, s.leg, s.toe, colors.body, true);
    if (muscle == Muscle.glutes) {
      final hips = _taper(s.leg.root, 6.6, s.leg.joint, 4.3)
        ..addPath(torso, Offset.zero);
      _tint(
        canvas,
        hips,
        Path()..addOval(Rect.fromCircle(center: at(0, -5) - up, radius: 6)),
      );
    }
    _arm(canvas, s.arm, s.wrist, colors.body, true);
  }

  void _frontBody(Canvas canvas, Skeleton s) {
    hipX = s.hip.dx;
    _leg(canvas, s.farLeg, s.farToe, colors.body, true);
    _leg(canvas, s.leg, s.toe, colors.body, true);
    final up = s.up, f = s.forward;
    final len = (s.neck - s.hip).distance;
    Offset at(double along, double out) => s.hip + up * (len * along) + f * out;
    Path both(Path Function(double side) build) =>
        Path.combine(PathOperation.union, build(-1), build(1));
    final torso = both(
      (d) => Path.combine(
        PathOperation.union,
        _taper(at(0.9, 0), 5, at(0.93, 7 * d), 4.4),
        Path.combine(
          PathOperation.union,
          _taper(at(0.82, 5.4 * d), 5.4, at(0.36, 3 * d), 5),
          _taper(at(0.36, 3 * d), 5, at(0.02, 4.2 * d), 5.8),
        ),
      ),
    );
    _head(canvas, s, colors.body);
    _shape(canvas, torso, colors.body);
    final patch = switch (muscle) {
      Muscle.chest => both(
        (d) => _taper(at(0.8, 3.2 * d), 3.1, at(0.84, 7 * d), 3),
      ),
      Muscle.abdominals => both(
        (d) => _taper(at(0.52, 1.8 * d), 1.7, at(0.08, 1.4 * d), 1.5),
      ),
      Muscle.lats => both(
        (d) => _taper(at(0.74, 9.2 * d), 3.4, at(0.34, 6.6 * d), 2.2),
      ),
      Muscle.upperBack => both(
        (d) => _taper(at(0.88, 2 * d), 2.6, at(0.72, 6 * d), 3),
      ),
      Muscle.traps => both(
        (d) => _taper(at(1.04, 1.5 * d), 2.4, at(0.99, 7 * d), 1.8),
      ),
      Muscle.lowerBack => _taper(at(0.4, 0), 4, at(0.1, 0), 4),
      Muscle.glutes => both(
        (d) => _taper(at(0.02, 4 * d), 4, at(-0.04, 4.4 * d), 4),
      ),
      _ => null,
    };
    if (patch != null) _tint(canvas, torso, patch);
    _arm(canvas, s.farArm, s.farWrist, colors.body, true);
    _arm(canvas, s.arm, s.wrist, colors.body, true);
  }

  // Gear

  Color _tone(Tone tone) => switch (tone) {
    Tone.weight => colors.weight,
    Tone.frame => colors.frame,
    Tone.cable => colors.weight.withValues(alpha: 0.7),
    Tone.band => colors.muscle,
  };

  void _gear(Canvas canvas, Gear gear, Skeleton s) {
    switch (gear) {
      case Disc():
        final c = gear.center.of(s);
        final color = _tone(gear.tone);
        if (!gear.isRing) {
          canvas.drawCircle(c, gear.radius, Paint()..color = color);
          return;
        }
        // Rings stay see-through, so the grip and the arm stay visible.
        canvas
          ..drawCircle(
            c,
            gear.radius,
            Paint()..color = color.withValues(alpha: 0.22),
          )
          ..drawCircle(
            c,
            gear.radius - 1,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          )
          ..drawCircle(c, 1.8, Paint()..color = color);
      case Beam():
        final a = gear.from.of(s), b = gear.to.of(s);
        final path = Path()..moveTo(a.dx, a.dy);
        final sag = gear.sagAt(s);
        if (sag == 0) {
          path.lineTo(b.dx, b.dy);
        } else {
          final m = (a + b) / 2 - Offset(0, sag * 2);
          path.quadraticBezierTo(m.dx, m.dy, b.dx, b.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = _tone(gear.tone)
            ..style = PaintingStyle.stroke
            ..strokeCap = gear.isSquare ? StrokeCap.butt : StrokeCap.round
            ..strokeWidth = gear.width,
        );
      case Dumbbell():
        final c = gear.center.of(s);
        final paint = Paint()..color = colors.weight;
        final angle = gear.angleAt(s);
        if (angle == null) {
          _shape(
            canvas,
            Path()..addOval(Rect.fromCircle(center: c, radius: 4.4)),
            colors.weight,
          );
          canvas.drawCircle(c, 1.4, Paint()..color = colors.background);
          return;
        }
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(angle * math.pi / 180)
          ..drawRect(const Rect.fromLTRB(-5, -0.9, 5, 0.9), paint);
        for (final x in [-6.0, 6.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(x, 0), width: 4, height: 8),
              const Radius.circular(1.2),
            ),
            paint,
          );
        }
        canvas.restore();
      case Kettlebell():
        final ball = gear.ball(s);
        final handle = gear.handle.of(s);
        canvas.drawCircle(
          Offset.lerp(handle, ball, 0.32)!,
          3,
          Paint()
            ..color = colors.weight
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7,
        );
        _shape(
          canvas,
          Path()..addOval(Rect.fromCircle(center: ball, radius: 5)),
          colors.weight,
        );
      case BarFront():
        final (a, b) = gear.ends(s);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = colors.weight
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 1.7,
        );
        if (gear.plate == 0) return;
        final d = (b - a) / (b - a).distance;
        for (final (p, sign) in [(a, 1.0), (b, -1.0)]) {
          for (final (offset, h) in [
            (3.0, gear.plate * 0.7),
            (6.0, gear.plate),
          ]) {
            final c = p + d * (offset * sign);
            final n = _ccw(d) * h;
            canvas.drawLine(
              c - n,
              c + n,
              Paint()
                ..color = colors.weight
                ..strokeCap = StrokeCap.round
                ..strokeWidth = 2.6,
            );
          }
        }
    }
  }
}

Offset _ccw(Offset v) {
  final d = v.distance;
  return d == 0 ? Offset.zero : Offset(-v.dy / d, v.dx / d);
}

/// The outline of two circles and the area between them.
Path _taper(Offset a, double ra, Offset b, double rb) {
  final path =
      Path()
        ..addOval(Rect.fromCircle(center: a, radius: ra))
        ..addOval(Rect.fromCircle(center: b, radius: rb));
  final d = (b - a).distance;
  if (d <= (ra - rb).abs()) return path;
  final base = math.atan2(b.dy - a.dy, b.dx - a.dx);
  final spread = math.acos((ra - rb) / d);
  Offset on(Offset c, double r, double angle) =>
      c + Offset(math.cos(angle), math.sin(angle)) * r;
  final hull =
      Path()..addPolygon([
        on(a, ra, base + spread),
        on(b, rb, base + spread),
        on(b, rb, base - spread),
        on(a, ra, base - spread),
      ], true);
  return Path.combine(PathOperation.union, path, hull);
}
