import 'dart:math' as math;
import 'dart:ui' show Offset;

/// A drawn figure for exercise demos. All artwork comes from the numbers in
/// `lib/shared/demo`, so it needs no image files and no third-party licence.
///
/// Units: a person is about 100 high. X points right and Y points up from the
/// floor. In side view the figure faces right.
///
/// Limb angles are absolute degrees: 0 points down, 90 forward (outward in
/// front view), 180 up. Torso angles are 0 upright, 90 face down, -90 face up.
abstract final class Bones {
  static const torso = 30.0;
  static const upperArm = 17.0;
  static const wrist = 15.0;

  /// Elbow to the middle of the fist.
  static const forearm = 18.5;
  static const thigh = 25.0;
  static const shin = 24.0;
  static const foot = 8.5;
  static const neck = 12.0;

  /// Half widths in front view.
  static const shoulders = 9.0;
  static const hips = 5.0;
}

Offset _unit(double degrees) {
  final r = degrees * math.pi / 180;
  return Offset(math.sin(r), -math.cos(r));
}

double _angleOf(Offset v) => math.atan2(v.dx, -v.dy) * 180 / math.pi;

double _mix(double a, double b, double t) => a + (b - a) * t;

double _mixAngle(double a, double b, double t, bool shortest) {
  if (!shortest) return _mix(a, b, t);
  final delta = (b - a + 180) % 360 - 180;
  return a + delta * t;
}

enum _Kind { aim, to, at }

/// An arm or a leg.
class Limb {
  /// Turns both parts to absolute angles.
  const Limb.aim(double upper, double lower)
    : _kind = _Kind.aim,
      _a = upper,
      _b = lower,
      _c = 0,
      _d = 0;

  /// Puts the end at a point and bends the joint to reach it. A negative [bend]
  /// bends the joint the other way.
  const Limb.to(double x, double y, {double bend = 1})
    : _kind = _Kind.to,
      _a = x,
      _b = y,
      _c = bend,
      _d = 0;

  /// Puts the joint and the end at fixed points. Use it for limbs that point
  /// towards the viewer and look shorter.
  const Limb.at(double jointX, double jointY, double endX, double endY)
    : _kind = _Kind.at,
      _a = jointX,
      _b = jointY,
      _c = endX,
      _d = endY;

  final _Kind _kind;
  final double _a, _b, _c, _d;
}

typedef LimbPoints = ({Offset root, Offset joint, Offset end});

/// One key position.
class Pose {
  const Pose(
    this.x,
    this.y,
    this.torso, {
    this.arm = const Limb.aim(2, 8),
    this.farArm,
    this.leg = const Limb.to(0, 3),
    this.farLeg,
    this.foot = 90,
    this.farFoot,
    this.hand = 0,
    this.head = 0,
    this.shrug = 0,
    this.length = 1,
  });

  /// The middle of the hips.
  final double x, y;
  final double torso;
  final Limb arm, leg;

  /// Null copies the near limb.
  final Limb? farArm, farLeg;
  final double foot;
  final double? farFoot;

  /// Bend of the wrist and of the neck, relative to the forearm and the torso.
  final double hand, head;

  /// Lifts the shoulders.
  final double shrug;

  /// Shortens a torso that leans towards the viewer.
  final double length;
}

/// Points of the figure that gear can stick to.
enum Joint {
  hand,
  farHand,
  hands,
  elbow,
  foot,
  farFoot,
  toe,
  knee,
  farKnee,
  hip,
  shoulder,
  head,

  /// Bar positions: on the upper back, on the front shoulders, on the hips.
  traps,
  rack,
  lap,
  chest,
  back,
}

/// The solved positions of one moment.
class Skeleton {
  Skeleton._({
    required this.isFront,
    required this.progress,
    required this.hip,
    required this.neck,
    required this.head,
    required this.torsoAngle,
    required this.arm,
    required this.farArm,
    required this.leg,
    required this.farLeg,
    required this.toe,
    required this.farToe,
    required this.wrist,
    required this.farWrist,
  });

  /// Solves the figure between two poses.
  factory Skeleton.between(
    Pose a,
    Pose b,
    double t, {
    required bool isFront,
    bool isCycle = false,
    double progress = 0,
  }) {
    double mix(double Function(Pose) f) => _mix(f(a), f(b), t);
    final torso = _mixAngle(a.torso, b.torso, t, isCycle);
    final hip = Offset(mix((p) => p.x), mix((p) => p.y));

    (Offset, Offset) roots(Pose p, Offset hip, double torso, int side) {
      final up = -_unit(-torso);
      final across = Offset(up.dy, -up.dx);
      final shoulder = hip + up * (Bones.torso * p.length + p.shrug);
      return isFront
          ? (
            shoulder + across * (Bones.shoulders * side),
            hip + across * (Bones.hips * side),
          )
          // A small shift separates the far limbs from the near ones.
          : side > 0
          ? (shoulder, hip)
          : (shoulder + const Offset(2, 1), hip + const Offset(2, 0.5));
    }

    LimbPoints limb(int side, {required bool isArm}) {
      Limb pick(Pose p) =>
          (isArm
              ? (side > 0 ? p.arm : p.farArm ?? p.arm)
              : (side > 0 ? p.leg : p.farLeg ?? p.leg));
      bool isCopy(Pose p) => side < 0 && (isArm ? p.farArm : p.farLeg) == null;
      final l1 = isArm ? Bones.upperArm : Bones.thigh;
      final l2 = isArm ? Bones.forearm : Bones.shin;

      LimbPoints solve(Pose p, Limb limb, Offset hip, double torso) {
        final r = roots(p, hip, torso, side);
        final root = isArm ? r.$1 : r.$2;
        // A copied limb mirrors in front view and shifts in side view.
        Offset place(double x, double y) =>
            !isCopy(p)
                ? Offset(x, y)
                : isFront
                ? Offset(2 * hip.dx - x, y)
                : Offset(x + 2, y + (isArm ? 1 : 0.5));
        switch (limb._kind) {
          case _Kind.aim:
            final flip = isFront ? side.toDouble() : 1.0;
            final joint = root + _unit(limb._a * flip) * l1;
            return (
              root: root,
              joint: joint,
              end: joint + _unit(limb._b * flip) * l2,
            );
          case _Kind.at:
            return (
              root: root,
              joint: place(limb._a, limb._b),
              end: place(limb._c, limb._d),
            );
          case _Kind.to:
            final target = place(limb._a, limb._b);
            return _reach(
              root,
              target,
              l1,
              l2,
              bend: limb._c,
              isArm: isArm,
              outward: isFront ? side : 0,
            );
        }
      }

      final la = pick(a), lb = pick(b);
      if (la._kind == lb._kind && la._kind != _Kind.at) {
        final mixed =
            la._kind == _Kind.aim
                ? Limb.aim(
                  _mixAngle(la._a, lb._a, t, isCycle),
                  _mixAngle(la._b, lb._b, t, isCycle),
                )
                : Limb.to(
                  _mix(la._a, lb._a, t),
                  _mix(la._b, lb._b, t),
                  bend: t < 0.5 ? la._c : lb._c,
                );
        // Copied targets move with the hips, so solve them in between.
        final p = _mixBody(a, b, t, torso);
        if (isCopy(a) == isCopy(b)) {
          return solve(
            Pose(
              p.x,
              p.y,
              p.torso,
              shrug: p.shrug,
              length: p.length,
              arm: mixed,
              leg: mixed,
              farArm: isCopy(a) ? null : mixed,
              farLeg: isCopy(a) ? null : mixed,
            ),
            mixed,
            hip,
            torso,
          );
        }
      }
      final from = solve(a, la, Offset(a.x, a.y), a.torso);
      final to = solve(b, lb, Offset(b.x, b.y), b.torso);
      final r = roots(_mixBody(a, b, t, torso), hip, torso, side);
      if (la._kind == _Kind.at || lb._kind == _Kind.at) {
        return (
          root: isArm ? r.$1 : r.$2,
          joint: Offset.lerp(from.joint, to.joint, t)!,
          end: Offset.lerp(from.end, to.end, t)!,
        );
      }
      double turn(
        Offset Function(LimbPoints) f,
        Offset Function(LimbPoints) g,
      ) => _mixAngle(
        _angleOf(f(from) - g(from)),
        _angleOf(f(to) - g(to)),
        t,
        true,
      );
      final root = isArm ? r.$1 : r.$2;
      final joint = root + _unit(turn((l) => l.joint, (l) => l.root)) * l1;
      return (
        root: root,
        joint: joint,
        end: joint + _unit(turn((l) => l.end, (l) => l.joint)) * l2,
      );
    }

    final arm = limb(1, isArm: true);
    final farArm = limb(-1, isArm: true);
    final leg = limb(1, isArm: false);
    final farLeg = limb(-1, isArm: false);
    final up = -_unit(-torso);
    final neck = hip + up * (Bones.torso * mix((p) => p.length));
    final headUp = -_unit(-(torso + mix((p) => p.head)));
    final footScale = isFront ? 0.45 : 1.0;
    Offset toe(LimbPoints l, double angle, int side) =>
        l.end +
        (isFront
            ? Offset(side * 1.5, -Bones.foot * footScale * 0.3)
            : _unit(angle) * Bones.foot);

    // The fist sits past the wrist, and can bend.
    final bend = mix((p) => p.hand);
    (Offset, LimbPoints) fist(LimbPoints l, int side) {
      final wrist = Offset.lerp(l.joint, l.end, Bones.wrist / Bones.forearm)!;
      final reach = l.end - wrist;
      final angle = _angleOf(reach) + bend * (isFront ? side : 1);
      return (
        wrist,
        (
          root: l.root,
          joint: l.joint,
          end: wrist + _unit(angle) * reach.distance,
        ),
      );
    }

    final near = fist(arm, 1);
    final far = fist(farArm, -1);
    return Skeleton._(
      isFront: isFront,
      progress: progress,
      hip: hip,
      neck: neck,
      head: neck + headUp * Bones.neck,
      torsoAngle: torso,
      arm: near.$2,
      farArm: far.$2,
      wrist: near.$1,
      farWrist: far.$1,
      leg: leg,
      farLeg: farLeg,
      toe: toe(leg, mix((p) => p.foot), 1),
      farToe: toe(farLeg, mix((p) => p.farFoot ?? p.foot), -1),
    );
  }

  static Pose _mixBody(Pose a, Pose b, double t, double torso) => Pose(
    _mix(a.x, b.x, t),
    _mix(a.y, b.y, t),
    torso,
    shrug: _mix(a.shrug, b.shrug, t),
    length: _mix(a.length, b.length, t),
  );

  static LimbPoints _reach(
    Offset root,
    Offset target,
    double l1,
    double l2, {
    required double bend,
    required bool isArm,
    required int outward,
  }) {
    final v = target - root;
    final d = v.distance.clamp((l1 - l2).abs() + 0.5, l1 + l2 - 0.01);
    final dir = v.distance == 0 ? const Offset(0, -1) : v / v.distance;
    final along = (d * d + l1 * l1 - l2 * l2) / (2 * d);
    final off = math.sqrt(math.max(0, l1 * l1 - along * along));
    // Counter-clockwise: in front of a hanging leg, behind a hanging arm.
    final n = Offset(-dir.dy, dir.dx);
    final double side;
    if (outward != 0) {
      side = (n.dx * outward >= 0 ? 1.0 : -1.0) * bend.sign;
    } else {
      side = (isArm ? -1.0 : 1.0) * bend.sign;
    }
    return (
      root: root,
      joint: root + dir * along + n * (off * side),
      end: root + dir * d,
    );
  }

  final bool isFront;

  /// 0 at the first pose, 1 at the last one.
  final double progress;
  final Offset hip, neck, head;
  final double torsoAngle;
  final LimbPoints arm, farArm, leg, farLeg;
  final Offset toe, farToe, wrist, farWrist;

  Offset get up => -_unit(-torsoAngle);

  /// Out of the chest in side view, to the near side in front view.
  Offset get forward => Offset(up.dy, -up.dx);

  Offset operator [](Joint joint) => switch (joint) {
    Joint.hand => arm.end,
    Joint.farHand => farArm.end,
    Joint.hands => (arm.end + farArm.end) / 2,
    Joint.elbow => arm.joint,
    Joint.foot => leg.end,
    Joint.farFoot => farLeg.end,
    Joint.toe => toe,
    Joint.knee => leg.joint,
    Joint.farKnee => farLeg.joint,
    Joint.hip => hip,
    Joint.shoulder => arm.root,
    Joint.head => head,
    Joint.traps => neck + up * 3 - forward * 7,
    Joint.rack => neck + up * 1 + forward * 9,
    Joint.lap => hip + forward * 9 + up * 2,
    Joint.chest => neck - up * 8 + forward * 9,
    Joint.back => neck - up * 6 - forward * 9,
  };
}

/// A fixed point, or a point that follows a [Joint].
class Pt {
  /// [x2] and [y2] are the values at the last pose, for gear that moves alone.
  const Pt(this.x, this.y, {this.x2, this.y2}) : joint = null;
  const Pt.on(Joint this.joint, [this.x = 0, this.y = 0, this.x2, this.y2]);

  final Joint? joint;
  final double x, y;
  final double? x2, y2;

  Offset of(Skeleton s) {
    final o = Offset(
      _mix(x, x2 ?? x, s.progress),
      _mix(y, y2 ?? y, s.progress),
    );
    return joint == null ? o : s[joint!] + o;
  }
}

enum Tone {
  /// Things the user holds.
  weight,

  /// Benches, machines, and floors.
  frame,
  cable,
  band,
}

/// Gear next to the figure.
sealed class Gear {
  const Gear({this.isInFront = false});

  /// Draws over the body.
  final bool isInFront;

  /// Points that must stay visible.
  Iterable<Offset> extents(Skeleton s);
}

/// A plate, ball, or wheel.
class Disc extends Gear {
  const Disc(
    this.center,
    this.radius, {
    this.isRing = true,
    this.tone = Tone.weight,
    super.isInFront = true,
  });

  final Pt center;
  final double radius;
  final bool isRing;
  final Tone tone;

  @override
  Iterable<Offset> extents(Skeleton s) {
    final c = center.of(s);
    return [c + Offset(radius, radius), c - Offset(radius, radius)];
  }
}

/// A line: cable, bar, pad, bench, or post.
class Beam extends Gear {
  const Beam(
    this.from,
    this.to, {
    this.width = 1.6,
    this.tone = Tone.frame,
    this.sag = 0,
    this.sag2,
    this.isSquare = false,
    super.isInFront,
  });

  final Pt from, to;
  final double width;
  final Tone tone;

  /// Lowers the middle, for ropes. [sag2] is the value at the last pose.
  final double sag;
  final double? sag2;

  /// Cuts the ends straight, for boxes.
  final bool isSquare;

  double sagAt(Skeleton s) => _mix(sag, sag2 ?? sag, s.progress);

  @override
  Iterable<Offset> extents(Skeleton s) => [
    from.of(s),
    to.of(s),
    if (sag != 0) (from.of(s) + to.of(s)) / 2 - Offset(0, sagAt(s)),
  ];
}

/// A dumbbell. Null [angle] shows its end.
class Dumbbell extends Gear {
  const Dumbbell(
    this.center, {
    this.angle,
    this.isHammer = false,
    super.isInFront = true,
  });

  final Pt center;
  final double? angle;

  /// Turns with the near forearm, for a neutral grip.
  final bool isHammer;

  double? angleAt(Skeleton s) =>
      isHammer ? _angleOf(s.arm.end - s.arm.joint) : angle;

  @override
  Iterable<Offset> extents(Skeleton s) => [
    center.of(s) + const Offset(6, 6),
    center.of(s) - const Offset(6, 6),
  ];
}

/// Hangs from the hand at [angle], where 0 is down. [angle2] is the value at
/// the last pose.
class Kettlebell extends Gear {
  const Kettlebell(
    this.handle, {
    this.angle = 0,
    this.angle2,
    super.isInFront = true,
  });

  final Pt handle;
  final double angle;
  final double? angle2;

  Offset ball(Skeleton s) =>
      handle.of(s) + _unit(_mix(angle, angle2 ?? angle, s.progress)) * 7;

  @override
  Iterable<Offset> extents(Skeleton s) => [
    ball(s) + const Offset(6, 6),
    ball(s) - const Offset(6, 6),
  ];
}

/// A barbell in front view, through both hands or at a height.
class BarFront extends Gear {
  const BarFront({
    this.left = const Pt.on(Joint.farHand),
    this.right = const Pt.on(Joint.hand),
    this.half = 34,
    this.plate = 10,
    super.isInFront = true,
  });

  final Pt left, right;
  final double half;

  /// 0 draws a bare bar.
  final double plate;

  (Offset, Offset) ends(Skeleton s) {
    final a = left.of(s), b = right.of(s);
    final d = (b - a) / math.max((b - a).distance, 0.01);
    final m = (a + b) / 2;
    return (m - d * half, m + d * half);
  }

  @override
  Iterable<Offset> extents(Skeleton s) {
    final (a, b) = ends(s);
    return [
      a - Offset(0, plate),
      a + Offset(0, plate),
      b,
      b + Offset(0, plate),
    ];
  }
}

class Demo {
  const Demo(
    this.poses, {
    this.gear = const [],
    this.isFront = false,
    this.isCycle = false,
    this.floor = true,
    int? stepMs,
  }) : stepMs = stepMs ?? (isCycle ? 320 : 1100);

  final List<Pose> poses;
  final List<Gear> gear;
  final bool isFront;

  /// Goes from the last pose to the first one. Otherwise the demo plays back.
  final bool isCycle;
  final bool floor;

  /// Lifts take about a second each way. Gaits need a quicker rhythm.
  final int stepMs;

  /// The pose for lists. The second one shows the movement best.
  int get still => poses.length > 1 ? 1 : 0;

  /// Steps of one loop: each entry moves from one pose to the next.
  List<(int, int)> get steps => [
    for (var i = 0; i + 1 < poses.length; i++) (i, i + 1),
    if (isCycle)
      (poses.length - 1, 0)
    else
      for (var i = poses.length - 1; i > 0; i--) (i, i - 1),
  ];

  Skeleton between(int from, int to, double t) {
    final last = math.max(1, poses.length - 1);
    return Skeleton.between(
      poses[from],
      poses[to],
      t,
      isFront: isFront,
      isCycle: isCycle,
      progress: _mix(from / last, to / last, t),
    );
  }

  Skeleton at(int pose) => between(pose, pose, 0);
}
