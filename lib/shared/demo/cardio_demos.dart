import 'figure.dart';
import 'full_body_demos.dart';
import 'shapes.dart';

/// Push off and land, once for each leg.
List<Pose> get _run {
  const fore = Limb.aim(35, 125), aft = Limb.aim(-50, 40);
  const mid = Limb.aim(-8, 82);
  const drive = Limb.aim(72, -12), push = Limb.aim(-22, -48);
  const land = Limb.aim(14, -12), kick = Limb.aim(8, -105);
  return const [
    Pose(
      0,
      55,
      8,
      leg: drive,
      farLeg: push,
      arm: aft,
      farArm: fore,
      foot: 80,
      farFoot: 20,
    ),
    Pose(
      0,
      51,
      8,
      leg: land,
      farLeg: kick,
      arm: mid,
      farArm: mid,
      foot: 90,
      farFoot: -20,
    ),
    Pose(
      0,
      55,
      8,
      leg: push,
      farLeg: drive,
      arm: fore,
      farArm: aft,
      foot: 20,
      farFoot: 80,
    ),
    Pose(
      0,
      51,
      8,
      leg: kick,
      farLeg: land,
      arm: mid,
      farArm: mid,
      foot: -20,
      farFoot: 90,
    ),
  ];
}

const _treadmill = [
  Beam(Pt(-38, -3), Pt(38, -3), width: 6),
  Beam(Pt(38, -3), Pt(42, 62), width: 3),
  Beam(Pt(42, 62), Pt(30, 64), width: 4),
];

/// Turns the pedals once. The figure sits at [hip].
Demo _pedal({
  required (double, double) hip,
  required double lean,
  required (double, double) crank,
  required List<Limb> arms,
  required List<Gear> gear,
}) {
  final (cx, cy) = crank;
  Limb foot(int step) {
    final a = step * 90.0;
    // 3 above the pedal. Turns forwards from the top.
    return Limb.to(cx + 8 * sinOf(a), cy + 3 + 8 * cosOf(a));
  }

  return Demo(
    [
      for (var i = 0; i < 4; i++)
        Pose(
          hip.$1,
          hip.$2,
          lean,
          arm: arms[i % arms.length],
          farArm: arms[(i + arms.length ~/ 2) % arms.length],
          leg: foot(i),
          farLeg: foot(i + 2),
        ),
    ],
    gear: [
      ...gear,
      Disc(Pt(cx, cy), 5, tone: Tone.frame, isInFront: false),
      Beam(Pt(cx, cy), const Pt.on(Joint.foot, 3, -3), width: 2),
      Beam(Pt(cx, cy), const Pt.on(Joint.farFoot, 3, -3), width: 2),
    ],
    isCycle: true,
    stepMs: 220,
  );
}

Demo _climb(List<Gear> gear, Limb arm) => Demo(
  [
    Pose(
      0,
      54,
      10,
      arm: arm,
      leg: const Limb.to(14, 21),
      farLeg: const Limb.to(-3, 6),
    ),
    Pose(
      0,
      54,
      10,
      arm: arm,
      leg: const Limb.to(-3, 6),
      farLeg: const Limb.to(14, 21),
    ),
  ],
  gear: gear,
  stepMs: 650,
);

final Map<String, Demo> cardioDemos = {
  'ex_running': Demo(_run, isCycle: true, stepMs: 190),
  'ex_treadmill_run': Demo(
    _run,
    gear: _treadmill,
    isCycle: true,
    floor: false,
    stepMs: 190,
  ),
  'ex_walking': Demo(gait(), isCycle: true),
  'ex_incline_treadmill_walk': Demo(
    gait(slope: 0.2, lean: 8, hipY: 50),
    gear: const [
      Beam(Pt(-38, -10.6), Pt(38, 4.6), width: 6),
      Beam(Pt(-34, -10), Pt(-34, -16), width: 3),
      Beam(Pt(36, 4), Pt(36, -16), width: 4),
      Beam(Pt(38, 4), Pt(42, 68), width: 3),
      Beam(Pt(42, 68), Pt(30, 70), width: 4),
    ],
    isCycle: true,
    floor: false,
  ),
  'ex_hiking': Demo(
    gait(slope: 0.3, lean: 14, hipY: 49),
    gear: const [
      Beam(Pt(-46, -14.5), Pt(46, 13), width: 2.4),
      Beam(
        Pt.on(Joint.back, -2, 0),
        Pt.on(Joint.back, -6, -12),
        width: 13,
        tone: Tone.weight,
      ),
    ],
    isCycle: true,
    floor: false,
  ),
  'ex_cycling': _pedal(
    hip: (-9, 61),
    lean: 48,
    crank: (4, 19),
    arms: const [Limb.to(34, 62)],
    gear: const [
      Disc(Pt(-30, 16), 16, tone: Tone.weight, isInFront: false),
      Disc(Pt(44, 16), 16, tone: Tone.weight, isInFront: false),
      Beam(Pt(-30, 16), Pt(4, 19), width: 2.4),
      Beam(Pt(-10, 50), Pt(4, 19), width: 2.4),
      Beam(Pt(-8, 45), Pt(33, 49), width: 2.4),
      Beam(Pt(4, 19), Pt(33, 47), width: 2.4),
      Beam(Pt(-30, 16), Pt(-8, 45), width: 2.4),
      Beam(Pt(32, 58), Pt(44, 16), width: 2.4),
      Beam(Pt(-17, 52), Pt(-3, 52), width: 4),
    ],
  ),
  'ex_stationary_bike': _pedal(
    hip: (-9, 61),
    lean: 18,
    crank: (4, 19),
    arms: const [Limb.to(29, 70)],
    gear: const [
      Beam(Pt(-22, 2), Pt(44, 2), width: 4),
      Beam(Pt(-12, 50), Pt(-4, 2), width: 3),
      Beam(Pt(-18, 52), Pt(-2, 52), width: 4),
      Disc(Pt(34, 18), 13, tone: Tone.frame, isInFront: false),
      Beam(Pt(4, 19), Pt(34, 18), width: 3),
      Beam(Pt(34, 18), Pt(28, 70), width: 3),
      Beam(Pt(28, 74), Pt(33, 82), width: 5),
    ],
  ),
  'ex_air_bike': _pedal(
    hip: (-9, 61),
    lean: 10,
    crank: (4, 19),
    arms: const [
      Limb.to(16, 73),
      Limb.to(22, 73),
      Limb.to(28, 73),
      Limb.to(22, 73),
    ],
    gear: const [
      Beam(Pt(-22, 2), Pt(48, 2), width: 4),
      Beam(Pt(-12, 50), Pt(-4, 2), width: 3),
      Beam(Pt(-18, 52), Pt(-2, 52), width: 4),
      Disc(Pt(40, 24), 19, tone: Tone.frame, isInFront: false),
      Beam(Pt(40, 7), Pt(40, 41), width: 1.6),
      Beam(Pt(23, 24), Pt(57, 24), width: 1.6),
      Beam(Pt(18, 24), Pt.on(Joint.farHand, 0, 4), width: 2.4),
      Beam(Pt(18, 24), Pt.on(Joint.hand, 0, 4), width: 2.4, isInFront: true),
    ],
  ),
  'ex_rowing_machine': Demo(
    const [
      Pose(13, 18, 26, arm: Limb.to(58, 38), leg: Limb.to(40, 13), foot: 130),
      Pose(-5, 18, 12, arm: Limb.to(36, 38), leg: Limb.to(40, 13), foot: 130),
      Pose(-6, 18, -22, arm: Limb.to(3, 36), leg: Limb.to(40, 13), foot: 130),
    ],
    gear: [
      const Beam(Pt(-26, 6), Pt(56, 6), width: 3),
      const Beam(Pt(-24, 6), Pt(-24, 0), width: 3),
      const Beam(Pt.on(Joint.hip, -7, -9), Pt.on(Joint.hip, 7, -9), width: 4),
      const Disc(Pt(68, 18), 15, tone: Tone.frame, isInFront: false),
      const Beam(Pt(46, 6), Pt(38, 22), width: 3),
      cableFrom(66, 30),
      bareBar,
    ],
    stepMs: 700,
  ),
  'ex_ski_erg': Demo(
    const [
      Pose(0, 53, 4, arm: Limb.aim(140, 158)),
      Pose(-13, 42, 52, arm: Limb.aim(-20, -28)),
    ],
    gear: [...tower(42, 114), cableFrom(42, 114), bareBar],
    stepMs: 800,
  ),
  'ex_elliptical': Demo(
    [
      for (final (near, far, reach, back) in [
        ((13.0, 13.0), (-13.0, 13.0), 14.0, 30.0),
        ((0.0, 8.0), (0.0, 20.0), 22.0, 22.0),
        ((-13.0, 13.0), (13.0, 13.0), 30.0, 14.0),
        ((0.0, 20.0), (0.0, 8.0), 22.0, 22.0),
      ])
        Pose(
          -2,
          58,
          5,
          arm: Limb.to(reach, 74),
          farArm: Limb.to(back, 74),
          leg: Limb.to(near.$1, near.$2),
          farLeg: Limb.to(far.$1, far.$2),
        ),
    ],
    gear: const [
      Beam(Pt(-34, 2), Pt(52, 2), width: 4),
      Disc(Pt(46, 20), 14, tone: Tone.frame, isInFront: false),
      Beam(Pt(-32, 6), Pt.on(Joint.farFoot, 0, -5), width: 2.4),
      Beam(Pt.on(Joint.farFoot, 0, -5), Pt(46, 20), width: 2.4),
      Beam(Pt(-32, 6), Pt.on(Joint.foot, 0, -5), width: 2.4),
      Beam(Pt.on(Joint.foot, 0, -5), Pt(46, 20), width: 2.4),
      Beam(Pt(30, 26), Pt.on(Joint.farHand, 0, 5), width: 2.4),
      Beam(Pt(30, 26), Pt.on(Joint.hand, 0, 5), width: 2.4, isInFront: true),
    ],
    isCycle: true,
  ),
  'ex_stair_climber': _climb(const [
    Beam(Pt(-26, 0), Pt(4, 0), width: 5),
    Beam(Pt(9, 15), Pt(26, 15), width: 5),
    Beam(Pt(8, 0), Pt(8, 15), width: 3),
    Beam(Pt(28, 30), Pt(42, 30), width: 5),
    Beam(Pt(27, 15), Pt(27, 30), width: 3),
    Beam(Pt(38, 30), Pt(38, 74), width: 3),
    Beam(Pt(38, 74), Pt(12, 62), width: 3),
  ], const Limb.to(26, 69)),
  'ex_swimming': Demo(
    [
      for (final (near, far, kick) in const [
        (Limb.aim(88, 90), Limb.aim(-80, -75), 6.0),
        (Limb.aim(10, 30), Limb.aim(-150, -230), -6.0),
        (Limb.aim(-80, -75), Limb.aim(88, 90), 6.0),
        (Limb.aim(-150, -230), Limb.aim(10, 30), -6.0),
      ])
        Pose(
          0,
          30,
          86,
          arm: near,
          farArm: far,
          leg: Limb.aim(-88 + kick, -90 + kick),
          farLeg: Limb.aim(-88 - kick, -90 - kick),
          foot: -85,
          head: -6,
        ),
    ],
    gear: const [
      Beam(Pt(-66, 34), Pt(84, 34), width: 1.4, tone: Tone.weight),
      Beam(Pt(-50, 16), Pt(-20, 16), width: 1.2),
      Beam(Pt(10, 10), Pt(50, 10), width: 1.2),
    ],
    isCycle: true,
    floor: false,
    stepMs: 500,
  ),
  'ex_jump_rope': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.at(15, 66, 27, 56), leg: Limb.to(5, 3)),
      Pose(0, 60, 0, arm: Limb.at(15, 74, 27, 63), leg: Limb.to(5, 11)),
    ],
    gear: [
      Beam(
        Pt.on(Joint.farHand),
        Pt.on(Joint.hand),
        width: 1.8,
        tone: Tone.band,
        sag: -56,
        sag2: 60,
        isInFront: true,
      ),
    ],
    isFront: true,
    stepMs: 260,
  ),
  'ex_jumping_jack': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.aim(6, 4), leg: Limb.to(5, 3)),
      Pose(0, 48, 0, arm: Limb.aim(148, 168), leg: Limb.to(23, 3)),
    ],
    isFront: true,
    stepMs: 480,
  ),
};
