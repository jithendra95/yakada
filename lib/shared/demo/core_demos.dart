import 'figure.dart';
import 'shapes.dart';

const _bar = Disc(Pt(2, 122), 2, isRing: false);

/// Lies on the back with bent knees and lifts the torso to [to] degrees.
Demo _sitUp(
  double to,
  Limb Function(double t) arm, [
  List<Gear> gear = const [],
]) => Demo([
  for (final t in [-90.0, to])
    Pose(0, 8, t, arm: arm(t), leg: const Limb.to(29, 3), head: 6),
], gear: gear);

Demo _hang(Pose top) => Demo(
  [
    fromShoulder(
      0,
      87,
      0,
      arm: const Limb.to(2, 122),
      leg: const Limb.aim(2, 0),
    ),
    top,
  ],
  gear: const [_bar],
);

/// Leans forward from the knees at (0, 4).
Pose kneelingLean(double knee, double torso, Limb arm) => Pose(
  Bones.thigh * sinOf(knee),
  4 + Bones.thigh * cosOf(knee),
  torso,
  arm: arm,
  leg: Limb.aim(-knee, -90),
  foot: -90,
);

final _plank = line(-45, 8, 80, arm: const Limb.at(33, 4, 50, 4), foot: 20);

/// A plank on one forearm, seen from the front.
Pose _side(double y, double t, {Limb far = const Limb.to(-45, 10)}) => Pose(
  2,
  y,
  t,
  arm: const Limb.at(34, 5, 49, 4),
  farArm: Limb.to(8, y + 11),
  leg: const Limb.to(-45, 5),
  farLeg: far,
);

final Map<String, Demo> coreDemos = {
  'ex_crunch': _sitUp(-66, handsAtHead),
  'ex_sit_up': _sitUp(-12, handsAtHead),
  'ex_weighted_sit_up': _sitUp(-12, crossedArms, const [
    Disc(Pt.on(Joint.chest), 7),
  ]),
  'ex_cable_crunch': Demo(
    [
      kneelingLean(-4, 18, handsAtHead(18)),
      kneelingLean(-14, 78, handsAtHead(78)),
    ],
    gear: [...tower(40, 116), cableFrom(40, 116)],
  ),
  'ex_machine_crunch': Demo(
    [
      for (final t in [-4.0, 42.0])
        Pose(0, 27, t, arm: handsAtHead(t), leg: feetAt(25)),
    ],
    gear: [
      ...bench(0, 27, -4),
      const Beam(Pt(-24, 0), Pt(-24, 98), width: 4),
      const Beam(Pt(-24, 40), Pt.on(Joint.back, 0, 0), width: 2.4),
      const Beam(
        Pt.on(Joint.chest, 2, 3),
        Pt.on(Joint.chest, 2, -3),
        width: 7,
        isInFront: true,
      ),
    ],
  ),
  'ex_russian_twist': const Demo([
    Pose(
      0,
      8,
      -6,
      length: 0.85,
      arm: Limb.to(-20, 12),
      farArm: Limb.to(-22, 15),
      leg: Limb.at(9, 24, 6, 9),
    ),
    Pose(
      0,
      8,
      6,
      length: 0.85,
      arm: Limb.to(22, 15),
      farArm: Limb.to(20, 12),
      leg: Limb.at(9, 24, 6, 9),
    ),
  ], isFront: true),
  'ex_hanging_leg_raise': _hang(
    fromShoulder(
      -2,
      87,
      -8,
      arm: const Limb.to(2, 122),
      leg: const Limb.aim(92, 92),
      foot: 130,
    ),
  ),
  'ex_hanging_knee_raise': _hang(
    fromShoulder(
      -2,
      87,
      -8,
      arm: const Limb.to(2, 122),
      leg: const Limb.aim(112, 4),
      foot: 80,
    ),
  ),
  'ex_toes_to_bar': _hang(
    fromShoulder(
      -8,
      89,
      -42,
      arm: const Limb.to(2, 122),
      leg: const Limb.aim(168, 172),
      foot: 190,
    ),
  ),
  'ex_lying_leg_raise': Demo([
    for (final a in [94.0, 178.0])
      Pose(
        0,
        8,
        -90,
        arm: const Limb.aim(84, 88),
        leg: Limb.aim(a, a),
        foot: a + 60,
      ),
  ]),
  'ex_reverse_crunch': Demo([
    fromShoulder(
      -30,
      8,
      -90,
      arm: const Limb.aim(84, 88),
      leg: const Limb.aim(160, 70),
      foot: 130,
    ),
    fromShoulder(
      -30,
      8,
      -114,
      arm: const Limb.aim(84, 88),
      leg: const Limb.aim(205, 115),
      foot: 175,
    ),
  ]),
  'ex_bicycle_crunch': Demo([
    Pose(
      0,
      8,
      -64,
      arm: handsAtHead(-64),
      leg: const Limb.aim(155, 70),
      farLeg: const Limb.aim(105, 102),
      foot: 130,
    ),
    Pose(
      0,
      8,
      -64,
      arm: handsAtHead(-64),
      leg: const Limb.aim(105, 102),
      farLeg: const Limb.aim(155, 70),
      foot: 130,
    ),
  ]),
  'ex_ab_wheel_rollout': Demo(
    [
      kneelingLean(8, 62, const Limb.to(32, 7)),
      kneelingLean(52, 80, const Limb.to(83, 7)),
    ],
    gear: const [Disc(Pt.on(Joint.hand), 7)],
  ),
  'ex_cable_woodchopper': Demo(
    const [
      Pose(
        0,
        51,
        3,
        arm: Limb.to(14, 109),
        farArm: Limb.to(12, 107),
        leg: Limb.to(13, 3),
      ),
      Pose(
        -2,
        46,
        -8,
        arm: Limb.to(-19, 50),
        farArm: Limb.to(-21, 48),
        leg: Limb.to(13, 3),
        farLeg: Limb.to(-13, 3),
      ),
    ],
    gear: [const Beam(Pt(48, 0), Pt(48, 122), width: 5), cableFrom(44, 116)],
    isFront: true,
  ),
  'ex_dumbbell_side_bend': Demo(
    [
      for (final t in [-4.0, 26.0])
        Pose(
          0,
          52,
          t,
          arm: Limb.aim(t < 0 ? 4 : 2, 4),
          farArm: Limb.aim(130 + t, 268 + t),
          leg: const Limb.to(8, 3),
        ),
    ],
    gear: const [Dumbbell(Pt.on(Joint.hand))],
    isFront: true,
  ),
  'ex_dead_bug': const Demo([
    Pose(
      0,
      8,
      -90,
      arm: Limb.aim(180, 180),
      farArm: Limb.aim(180, 180),
      leg: Limb.aim(180, 90),
      farLeg: Limb.aim(178, 90),
      foot: 150,
    ),
    Pose(
      0,
      8,
      -90,
      arm: Limb.aim(180, 180),
      farArm: Limb.aim(258, 262),
      leg: Limb.aim(98, 98),
      farLeg: Limb.aim(178, 90),
      foot: 150,
    ),
  ]),
  'ex_mountain_climber': Demo([
    for (final near in [true, false])
      Pose(
        1,
        27,
        70,
        arm: const Limb.to(30, 3),
        leg: Limb.to(near ? 3.5 : -44.5, 8),
        farLeg: Limb.to(near ? -44.5 : 3.5, 8),
        foot: 20,
      ),
  ], stepMs: 450),
  'ex_plank': Demo([_plank]),
  'ex_weighted_plank': Demo(
    [_plank],
    gear: const [
      Beam(
        Pt.on(Joint.back, 4, 1),
        Pt.on(Joint.back, -14, -2),
        width: 4,
        tone: Tone.weight,
      ),
    ],
  ),
  'ex_side_plank': Demo([_side(23, 75)], isFront: true),
  'ex_copenhagen_plank': Demo(
    [_side(25, 78, far: const Limb.to(-46, 25))],
    gear: const [
      Beam(Pt(-62, 18), Pt(-34, 18), width: 4),
      Beam(Pt(-58, 18), Pt(-58, 0), width: 2),
      Beam(Pt(-38, 18), Pt(-38, 0), width: 2),
    ],
    isFront: true,
  ),
  'ex_hollow_hold': const Demo([
    Pose(
      0,
      7,
      -72,
      arm: Limb.aim(246, 248),
      leg: Limb.aim(106, 106),
      foot: 115,
      head: 8,
    ),
  ]),
  'ex_l_sit': Demo(
    [
      fromShoulder(
        0,
        46,
        2,
        arm: const Limb.to(3, 12),
        leg: const Limb.aim(92, 92),
        foot: 110,
      ),
    ],
    gear: const [
      Beam(Pt(-10, 9), Pt(16, 9), width: 3),
      Beam(Pt(-7, 9), Pt(-7, 0), width: 3),
      Beam(Pt(13, 9), Pt(13, 0), width: 3),
    ],
  ),
};
