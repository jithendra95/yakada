import 'core_demos.dart';
import 'figure.dart';
import 'shapes.dart';

/// Stands up from a squat. [bottom] gets the arms for its torso angle.
Demo _squat(
  Limb Function(double t) arm,
  Pose Function(Limb Function(double t) arm) bottom,
  List<Gear> gear,
) => Demo([Pose(0, 52, 0, arm: arm(0)), bottom(arm)], gear: gear);

Pose _low(Limb Function(double) arm, double x, double y, double t) =>
    Pose(x, y, t, arm: arm(t));

const _box = [
  Beam(Pt(-34, 17), Pt(-12, 17), width: 5),
  Beam(Pt(-32, 16), Pt(-32, 0), width: 3),
  Beam(Pt(-14, 16), Pt(-14, 0), width: 3),
];

/// From standing to a split stance with the back knee near the floor.
Demo _lunge(Limb Function(double t) arm, List<Gear> gear) => Demo([
  Pose(0, 52, 0, arm: arm(0), farLeg: const Limb.to(2, 3)),
  Pose(
    0,
    29,
    2,
    arm: arm(2),
    leg: const Limb.to(24, 3),
    farLeg: const Limb.to(-29, 9),
    farFoot: 30,
  ),
], gear: gear);

Limb _hanging(double t) => straightArms;

/// Bends at the hips with a weight in the hands.
Demo _deadlift(Pose bottom, List<Gear> gear, {double handX = 5}) =>
    Demo([bottom, Pose(0, 52, -2, arm: Limb.to(handX, 47))], gear: gear);

const _floorBar = [Disc(Pt.on(Joint.hand), 11)];

Demo _hipThrust(
  double shoulderY,
  double low,
  double high,
  List<Gear> gear, {
  bool single = false,
}) => Demo([
  for (final t in [low, high])
    fromShoulder(
      -29,
      shoulderY,
      t,
      arm: Limb.aim(4 - t, 12 - t),
      leg: const Limb.to(24, 3),
      farLeg: single ? const Limb.aim(116, 116) : null,
      foot: 90,
      head: 12,
    ),
], gear: gear);

const _thrustBench = [
  Beam(Pt(-54, 16), Pt(-32, 16), width: 5),
  Beam(Pt(-50, 16), Pt(-50, 0), width: 2),
  Beam(Pt(-36, 16), Pt(-36, 0), width: 2),
];

/// Sits in front view and moves the knees.
Demo _hipMachine(double from, double to, double pad) => Demo(
  [
    for (final x in [from, to])
      Pose(
        0,
        28,
        0,
        arm: const Limb.at(19, 45, 14, 29),
        leg: Limb.at(x, 24, x + 1, 3),
      ),
  ],
  gear: [
    const Beam(Pt(0, 20), Pt(0, 72), width: 16),
    const Beam(Pt(-14, 17), Pt(14, 17), width: 5),
    const Beam(Pt(0, 15), Pt(0, 0), width: 3),
    Beam(Pt.on(Joint.knee, pad, 4), Pt.on(Joint.knee, pad, -5), width: 5),
    Beam(
      Pt.on(Joint.farKnee, -pad, 4),
      Pt.on(Joint.farKnee, -pad, -5),
      width: 5,
    ),
  ],
  isFront: true,
);

/// Lifts the heels with the toes on a block. [foot] is the angle of the foot.
Pose _heel(double foot, double toeY, Limb arm, {Limb? farLeg}) {
  final x = 8.5 - Bones.foot * sinOf(foot);
  final y = toeY + Bones.foot * cosOf(foot);
  return Pose(
    x,
    y + 48.9,
    0,
    arm: arm,
    leg: Limb.to(x, y),
    farLeg: farLeg,
    foot: foot,
  );
}

const _block = Beam(Pt(4, 3.4), Pt(20, 3.4), width: 6.8, isSquare: true);

List<Gear> _legPress(Joint at) => [
  ...bench(0, 18, -45),
  const Beam(Pt(0, 4), Pt(66, 62), width: 3),
  Beam(Pt.on(at, 7, -4), Pt.on(at, -8, 12), width: 4),
  Disc(Pt.on(at, 11, 9), 9, isInFront: false),
];

Pose _press(double x, double y, double foot) => Pose(
  0,
  18,
  -45,
  arm: const Limb.aim(42, 62),
  leg: Limb.to(x, y),
  foot: foot,
);

/// A seat with a lever that turns around the knee.
Demo _kneeMachine(double from, double to, List<Gear> gear) => Demo(
  [
    for (final a in [from, to])
      Pose(
        0,
        32,
        -12,
        arm: const Limb.to(3, 28),
        leg: Limb.aim(88, a),
        foot: a + 80,
      ),
  ],
  gear: [
    ...bench(0, 32, -12, seat: 18),
    const Beam(Pt.on(Joint.knee), Pt.on(Joint.foot), width: 2.4),
    ...gear,
  ],
);

final Map<String, Demo> legDemos = {
  'ex_barbell_back_squat': _squat(
    holdOnBack,
    (arm) => _low(arm, -17, 27, 38),
    const [Disc(Pt.on(Joint.traps), 10)],
  ),
  'ex_barbell_front_squat': _squat(
    holdOnFront,
    (arm) => _low(arm, -14, 25, 16),
    const [Disc(Pt.on(Joint.rack), 10)],
  ),
  'ex_barbell_box_squat': _squat(
    holdOnBack,
    (arm) => _low(arm, -21, 29, 42),
    const [..._box, Disc(Pt.on(Joint.traps), 10)],
  ),
  'ex_barbell_overhead_squat': _squat(
    (t) => t == 0 ? const Limb.to(1, 117) : const Limb.to(-1, 88),
    (arm) => _low(arm, -16, 26, 26),
    const [plate],
  ),
  'ex_dumbbell_goblet_squat': _squat(
    (_) => goblet,
    (arm) => _low(arm, -14, 25, 18),
    const [Dumbbell(Pt.on(Joint.hand, 0, -3), angle: 90)],
  ),
  'ex_kettlebell_goblet_squat': _squat(
    (_) => goblet,
    (arm) => _low(arm, -14, 25, 18),
    const [Kettlebell(Pt.on(Joint.hand, 1, 2))],
  ),
  'ex_smith_machine_squat': Demo(
    [
      Pose(-1, 51, 0, arm: holdOnBack(0), leg: const Limb.to(8, 3)),
      Pose(-8, 27, 14, arm: holdOnBack(14), leg: const Limb.to(8, 3)),
    ],
    gear: const [
      Beam(Pt(-8, 0), Pt(-8, 112), width: 2.6),
      Disc(Pt.on(Joint.traps), 10),
    ],
  ),
  'ex_machine_hack_squat': const Demo(
    [
      Pose(-8, 53, -20, arm: Limb.aim(20, 160), leg: Limb.to(10, 9), foot: 105),
      Pose(0, 31, -20, arm: Limb.aim(20, 160), leg: Limb.to(10, 9), foot: 105),
    ],
    gear: [
      Beam(Pt(-42, 108), Pt(-3, 1), width: 3),
      Beam(Pt.on(Joint.hip, -9, -4), Pt.on(Joint.shoulder, -8, 3), width: 5),
      Beam(Pt.on(Joint.shoulder, -8, 8), Pt.on(Joint.shoulder, 5, 9), width: 4),
      Beam(Pt(2, 3), Pt(24, 9), width: 4),
      Disc(Pt.on(Joint.shoulder, -16, -8), 9, isInFront: false),
    ],
  ),
  'ex_machine_leg_press': Demo([
    _press(35, 50, 225),
    _press(18, 34, 225),
  ], gear: _legPress(Joint.foot)),
  'ex_machine_leg_extension': _kneeMachine(5, 86, const [
    Disc(Pt.on(Joint.foot, 2, 3), 3.4, isRing: false, tone: Tone.frame),
  ]),
  'ex_machine_seated_leg_curl': _kneeMachine(84, -12, const [
    Beam(Pt(12, 41), Pt(20, 41), width: 5),
    Disc(Pt.on(Joint.foot, -2, -3), 3.4, isRing: false, tone: Tone.frame),
  ]),
  'ex_dumbbell_bulgarian_split_squat': Demo(
    [
      for (final (x, y, t) in [(-4.0, 50.0, 8.0), (-9.0, 31.0, 16.0)])
        Pose(
          x,
          y,
          t,
          arm: straightArms,
          leg: const Limb.to(5, 3),
          farLeg: const Limb.to(-40, 24),
          farFoot: -80,
        ),
    ],
    gear: const [
      Beam(Pt(-62, 17), Pt(-38, 17), width: 5),
      Beam(Pt(-58, 16), Pt(-58, 0), width: 2),
      Beam(Pt(-42, 16), Pt(-42, 0), width: 2),
      farDumbbellAlong,
      dumbbellAlong,
    ],
  ),
  'ex_barbell_lunge': _lunge(holdOnBack, const [Disc(Pt.on(Joint.traps), 9)]),
  'ex_dumbbell_lunge': _lunge(_hanging, const [
    farDumbbellAlong,
    dumbbellAlong,
  ]),
  'ex_bodyweight_lunge': _lunge((_) => onHip, const []),
  'ex_dumbbell_walking_lunge': Demo(
    [
      for (final near in [true, false]) ...[
        Pose(
          0,
          52,
          0,
          arm: straightArms,
          leg: Limb.to(0, near ? 3 : 3.1),
          farLeg: const Limb.to(2, 3),
        ),
        Pose(
          0,
          29,
          2,
          arm: straightArms,
          leg: near ? const Limb.to(24, 3) : const Limb.to(-29, 9),
          farLeg: near ? const Limb.to(-29, 9) : const Limb.to(24, 3),
          foot: near ? 90 : 30,
          farFoot: near ? 30 : 90,
        ),
      ],
    ],
    gear: const [farDumbbellAlong, dumbbellAlong],
    isCycle: true,
    stepMs: 900,
  ),
  'ex_dumbbell_step_up': const Demo(
    [
      Pose(
        -5,
        50,
        10,
        arm: straightArms,
        leg: Limb.to(20, 25),
        farLeg: Limb.to(-8, 3),
      ),
      Pose(
        18,
        73,
        0,
        arm: straightArms,
        leg: Limb.to(20, 25),
        farLeg: Limb.to(22, 25),
      ),
    ],
    gear: [
      Beam(Pt(14, 19), Pt(38, 19), width: 5),
      Beam(Pt(16, 18), Pt(16, 0), width: 3),
      Beam(Pt(36, 18), Pt(36, 0), width: 3),
      farDumbbellAlong,
      dumbbellAlong,
    ],
  ),
  'ex_air_squat': const Demo([stand, Pose(-17, 27, 34, arm: Limb.aim(88, 90))]),
  'ex_jump_squat': const Demo([
    stand,
    Pose(-16, 29, 38, arm: Limb.aim(-45, -30)),
    Pose(0, 70, 0, arm: Limb.aim(166, 172), leg: Limb.aim(4, -6), foot: 30),
  ], stepMs: 550),
  'ex_pistol_squat': const Demo([
    Pose(0, 52, 0, arm: Limb.aim(60, 66), farLeg: Limb.aim(25, 25)),
    Pose(
      -16,
      24,
      40,
      arm: Limb.aim(88, 90),
      farLeg: Limb.aim(88, 86),
      farFoot: 140,
    ),
  ]),
  'ex_wall_sit': Demo(
    [Pose(0, 28, 0, arm: const Limb.aim(8, 80), leg: feetAt(25))],
    gear: const [Beam(Pt(-10, 0), Pt(-10, 112), width: 3)],
  ),
  'ex_weighted_wall_sit': Demo(
    [Pose(0, 28, 0, arm: const Limb.aim(8, 80), leg: feetAt(25))],
    gear: const [
      Beam(Pt(-10, 0), Pt(-10, 112), width: 3),
      Beam(Pt(8, 36), Pt(24, 36), width: 4, tone: Tone.weight, isInFront: true),
    ],
  ),
  'ex_box_jump': const Demo(
    [
      Pose(-14, 31, 40, arm: Limb.aim(-50, -35)),
      Pose(18, 68, 18, arm: Limb.aim(95, 110), leg: Limb.aim(82, -8), foot: 80),
      Pose(34, 60, 28, arm: Limb.aim(70, 90), leg: Limb.to(46, 31)),
    ],
    gear: [Beam(Pt(33, 13.5), Pt(61, 13.5), width: 27, isSquare: true)],
    stepMs: 600,
  ),
  'ex_barbell_deadlift': _deadlift(
    const Pose(-16, 33, 62, arm: Limb.to(9, 12)),
    _floorBar,
  ),
  'ex_trap_bar_deadlift':
      _deadlift(const Pose(-13, 33, 48, arm: Limb.to(4, 19)), const [
        Beam(
          Pt.on(Joint.hand, -14),
          Pt.on(Joint.hand, 14),
          width: 2.4,
          tone: Tone.weight,
          isInFront: true,
        ),
        Disc(Pt.on(Joint.hand, 0, -6), 11, isInFront: false),
      ], handX: 2),
  'ex_barbell_sumo_deadlift': const Demo(
    [
      Pose(0, 27, 0, length: 0.72, arm: Limb.to(7, 12), leg: Limb.to(25, 3)),
      Pose(0, 47, 0, arm: Limb.to(7, 43), leg: Limb.to(23, 3)),
    ],
    gear: [BarFront(half: 42, plate: 11)],
    isFront: true,
  ),
  'ex_barbell_romanian_deadlift': const Demo(
    [
      Pose(0, 52, -2, arm: Limb.to(5, 47)),
      Pose(-16, 47, 76, arm: Limb.to(8, 22)),
    ],
    gear: [plate],
  ),
  'ex_dumbbell_romanian_deadlift': const Demo(
    [
      Pose(0, 52, -2, arm: Limb.to(5, 47)),
      Pose(-16, 47, 76, arm: Limb.to(9, 22)),
    ],
    gear: [farDumbbell, dumbbell],
  ),
  // The dumbbell hangs on the side of the free leg.
  'ex_dumbbell_single_leg_romanian_deadlift': const Demo(
    [
      Pose(
        0,
        52,
        0,
        arm: Limb.aim(-6, 0),
        farArm: Limb.to(7, 47),
        farLeg: Limb.aim(-4, -12),
      ),
      Pose(
        -5,
        50,
        80,
        arm: Limb.aim(-40, -35),
        farArm: Limb.to(27, 21),
        farLeg: Limb.aim(-84, -86),
        farFoot: -30,
      ),
    ],
    gear: [Dumbbell(Pt.on(Joint.farHand), angle: 0)],
  ),
  'ex_machine_lying_leg_curl': Demo(
    [
      for (final a in [-90.0, -192.0])
        Pose(
          0,
          32,
          90,
          arm: const Limb.to(40, 13),
          leg: Limb.aim(-90, a),
          foot: a + 60,
          head: -12,
        ),
    ],
    gear: const [
      Beam(Pt(-20, 22), Pt(42, 22), width: 4),
      Beam(Pt(-12, 22), Pt(-12, 0), width: 3),
      Beam(Pt(36, 22), Pt(36, 0), width: 3),
      Beam(Pt.on(Joint.knee), Pt.on(Joint.foot), width: 2.4),
      Disc(
        Pt.on(Joint.foot, 0, 4, -4, 0),
        3.4,
        isRing: false,
        tone: Tone.frame,
      ),
    ],
  ),
  'ex_nordic_curl': Demo(
    [
      kneelingLean(0, 0, const Limb.aim(20, 120)),
      kneelingLean(62, 62, const Limb.aim(0, 60)),
    ],
    gear: const [
      Beam(Pt(-30, 9), Pt(-22, 9), width: 6),
      Beam(Pt(-33, 0), Pt(-33, 10), width: 3),
    ],
  ),
  'ex_machine_glute_ham_raise': Demo(
    [
      for (final t in [88.0, 12.0])
        Pose(
          Bones.thigh * sinOf(t),
          44 + Bones.thigh * cosOf(t),
          t,
          arm: crossedArms(t),
          leg: Limb.aim(-t, -90),
          foot: 0,
        ),
    ],
    gear: const [
      Disc(Pt(3, 36), 7, isRing: false, tone: Tone.frame, isInFront: false),
      Beam(Pt(3, 32), Pt(3, 0), width: 3),
      Beam(Pt(-29, 32), Pt(-29, 54), width: 3),
      Beam(Pt(-22, 50), Pt(-20, 50), width: 5),
      Beam(Pt(-29, 34), Pt(-29, 0), width: 3),
      Beam(Pt(-29, 6), Pt(3, 6), width: 3),
    ],
  ),
  'ex_suspension_leg_curl': Demo(
    [
      fromShoulder(
        -35,
        8,
        -98,
        arm: const Limb.aim(84, 88),
        leg: const Limb.to(43, 20),
        foot: 170,
      ),
      fromShoulder(
        -35,
        8,
        -122,
        arm: const Limb.aim(84, 88),
        leg: const Limb.to(15, 20),
        foot: 130,
      ),
    ],
    gear: const [
      Beam(Pt(32, 106), Pt.on(Joint.foot), tone: Tone.cable, isInFront: true),
      Beam(Pt(18, 106), Pt(46, 106), width: 3),
    ],
  ),
  'ex_cable_pull_through': const Demo(
    [
      Pose(-15, 46, 74, arm: Limb.to(-8, 29)),
      Pose(0, 52, -2, arm: Limb.to(6, 47)),
    ],
    gear: [
      Beam(Pt(-62, 0), Pt(-62, 112), width: 5),
      Beam(Pt(-58, 10), Pt.on(Joint.hand), width: 1.2, tone: Tone.cable),
      bareBar,
    ],
  ),
  'ex_barbell_hip_thrust': _hipThrust(28, -56, -92, const [
    ..._thrustBench,
    Disc(Pt.on(Joint.lap), 10),
  ]),
  'ex_machine_hip_thrust': _hipThrust(28, -56, -92, const [
    ..._thrustBench,
    Beam(Pt(48, 0), Pt(48, 40), width: 4),
    Beam(Pt(48, 34), Pt.on(Joint.lap, 0, 2), width: 3),
    Beam(
      Pt.on(Joint.lap, -4, 1),
      Pt.on(Joint.lap, 4, 1),
      width: 7,
      isInFront: true,
    ),
  ]),
  'ex_glute_bridge': _hipThrust(8, -90, -120, const []),
  'ex_single_leg_glute_bridge': _hipThrust(
    8,
    -90,
    -120,
    const [],
    single: true,
  ),
  'ex_cable_glute_kickback': Demo(
    [
      const Pose(
        0,
        51,
        24,
        arm: Limb.to(38, 62),
        leg: Limb.aim(12, -4),
        farLeg: Limb.to(4, 3),
        foot: 80,
        farFoot: 90,
      ),
      const Pose(
        0,
        51,
        30,
        arm: Limb.to(38, 62),
        leg: Limb.aim(-52, -58),
        farLeg: Limb.to(4, 3),
        foot: 30,
        farFoot: 90,
      ),
    ],
    gear: [
      ...tower(40, 6),
      const Beam(Pt(38, 62), Pt(45, 62), width: 3),
      cableFrom(40, 6, Joint.foot),
    ],
  ),
  'ex_kettlebell_swing': const Demo(
    [
      Pose(-16, 43, 66, arm: Limb.to(-12, 30)),
      Pose(0, 52, -3, arm: Limb.aim(86, 88)),
    ],
    gear: [Kettlebell(Pt.on(Joint.hand), angle: -50, angle2: 88)],
    stepMs: 700,
  ),
  'ex_machine_hip_abduction': _hipMachine(7, 22, 6),
  'ex_machine_hip_adduction': _hipMachine(22, 7, -6),
  'ex_band_lateral_walk': const Demo(
    [
      Pose(
        -10,
        45,
        0,
        arm: Limb.at(8, 62, -6, 68),
        leg: Limb.to(-1, 3),
        farLeg: Limb.to(-19, 3),
      ),
      Pose(
        2,
        44,
        0,
        arm: Limb.at(20, 61, 6, 67),
        leg: Limb.to(23, 3),
        farLeg: Limb.to(-19, 3),
      ),
      Pose(
        14,
        45,
        0,
        arm: Limb.at(32, 62, 18, 68),
        leg: Limb.to(23, 3),
        farLeg: Limb.to(5, 3),
      ),
    ],
    gear: [
      Beam(
        Pt.on(Joint.farKnee, 0, 3),
        Pt.on(Joint.knee, 0, 3),
        width: 3,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
    isFront: true,
    stepMs: 700,
  ),
  // Lies on one side, seen from the front.
  'ex_band_clamshell': const Demo(
    [
      Pose(
        0,
        13,
        -88,
        arm: Limb.at(-22, 10, -10, 5),
        farArm: Limb.at(-44, 5, -52, 8),
        leg: Limb.at(21, 15, 42, 11),
        farLeg: Limb.at(21, 7, 42, 5),
      ),
      Pose(
        0,
        13,
        -88,
        arm: Limb.at(-22, 10, -10, 5),
        farArm: Limb.at(-44, 5, -52, 8),
        leg: Limb.at(17, 34, 42, 12),
        farLeg: Limb.at(21, 7, 42, 5),
      ),
    ],
    gear: [
      Beam(
        Pt.on(Joint.farKnee, -3),
        Pt.on(Joint.knee, -3),
        width: 3,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
    isFront: true,
  ),
  'ex_dumbbell_sumo_squat': const Demo(
    [
      Pose(0, 47, 0, arm: Limb.to(2, 42), leg: Limb.to(23, 3)),
      Pose(0, 27, 0, arm: Limb.to(2, 23), leg: Limb.to(23, 3)),
    ],
    gear: [Dumbbell(Pt.on(Joint.hands, 0, -4), angle: 90)],
    isFront: true,
  ),
  'ex_cossack_squat': const Demo([
    Pose(0, 45, 0, arm: Limb.at(15, 60, 3, 66), leg: Limb.to(27, 3)),
    Pose(
      20,
      25,
      6,
      arm: Limb.at(37, 38, 25, 45),
      farArm: Limb.at(6, 40, 22, 45),
      leg: Limb.to(27, 3),
      farLeg: Limb.to(-27, 3),
    ),
  ], isFront: true),
  // Lies on the back, seen from above.
  'ex_adductor_squeeze': const Demo(
    [
      Pose(0, 50, 0, arm: Limb.aim(28, 20), leg: Limb.at(12, 28, 9, 14)),
      Pose(0, 50, 0, arm: Limb.aim(28, 20), leg: Limb.at(9.5, 28, 8, 14)),
    ],
    gear: [Disc(Pt(0, 28), 7, isRing: false)],
    isFront: true,
    floor: false,
  ),
  'ex_machine_standing_calf_raise': Demo(
    [
      for (final f in [108.0, 42.0]) _heel(f, 9, const Limb.aim(40, 168)),
    ],
    gear: const [
      _block,
      Beam(Pt(-26, 0), Pt(-26, 110), width: 4),
      Beam(Pt(-26, 84), Pt.on(Joint.shoulder, 0, 9), width: 3),
      Beam(
        Pt.on(Joint.shoulder, -5, 8),
        Pt.on(Joint.shoulder, 7, 8),
        width: 6,
        isInFront: true,
      ),
    ],
  ),
  'ex_calf_raise': Demo(
    [
      for (final f in [108.0, 42.0]) _heel(f, 9, straightArms),
    ],
    gear: const [_block],
  ),
  'ex_dumbbell_single_leg_calf_raise': Demo(
    [
      for (final f in [108.0, 42.0])
        Pose(
          _heel(f, 9, straightArms).x,
          _heel(f, 9, straightArms).y,
          0,
          arm: straightArms,
          farArm: const Limb.to(26, 78),
          leg: _heel(f, 9, straightArms).leg,
          farLeg: const Limb.aim(14, -70),
          foot: f,
          farFoot: 20,
        ),
    ],
    gear: const [_block, Beam(Pt(30, 0), Pt(30, 112), width: 3), dumbbellAlong],
  ),
  'ex_machine_seated_calf_raise': Demo(
    [
      for (final (x, y, f) in [(22.0, 8.0, 108.0), (24.0, 17.0, 45.0)])
        Pose(0, 30, 2, arm: const Limb.to(20, 41), leg: Limb.to(x, y), foot: f),
    ],
    gear: const [
      Beam(Pt(-14, 20.5), Pt(10, 20.5), width: 4),
      Beam(Pt(-2, 20), Pt(-2, 0), width: 3),
      Beam(Pt(28, 5), Pt(40, 5), width: 7),
      Beam(Pt(46, 0), Pt(46, 30), width: 3),
      Beam(Pt(46, 26), Pt.on(Joint.knee, 0, 7), width: 2.6),
      Beam(
        Pt.on(Joint.knee, -7, 7),
        Pt.on(Joint.knee, 1, 7),
        width: 5,
        isInFront: true,
      ),
      Disc(Pt.on(Joint.knee, 14, 9), 7),
    ],
  ),
  'ex_machine_calf_press': Demo([
    _press(35, 48, 240),
    _press(35, 48, 180),
  ], gear: _legPress(Joint.toe)),
  'ex_tibialis_raise': Demo(
    [
      for (final f in [90.0, 135.0])
        line(22, 3, -14, arm: const Limb.aim(4, 8), foot: f),
    ],
    gear: const [Beam(Pt(-6, 0), Pt(-6, 112), width: 3)],
  ),
};
