import 'figure.dart';
import 'shapes.dart';

/// A curl or an extension: the elbow stays, and the forearm turns.
Demo _hinge(
  double upper,
  double from,
  double to,
  List<Gear> gear, {
  Pose Function(Limb arm)? pose,
  double? upperEnd,
}) {
  final body = pose ?? (arm) => Pose(0, 52, 0, arm: arm);
  return Demo([
    body(Limb.aim(upper, from)),
    body(Limb.aim(upperEnd ?? upper, to)),
  ], gear: gear);
}

Demo _curl(List<Gear> gear) => _hinge(0, 6, 142, gear, upperEnd: 12);

Pose _preacher(Limb arm) =>
    Pose(-8, 27, 15, arm: arm, leg: const Limb.to(16, 3));

const _preacherBench = [
  Beam(Pt(-20, 17.5), Pt(0, 17.5), width: 4),
  Beam(Pt(-10, 17), Pt(-10, 0), width: 3),
  Beam(Pt(1, 47), Pt(15, 35), width: 6),
  Beam(Pt(10, 37), Pt(10, 0), width: 3),
];

/// Sits with the forearms on the thighs. Only the wrist moves.
Demo _wristCurl(Gear gear, double from, double to) => Demo(
  [
    for (final bend in [from, to])
      Pose(
        0,
        27,
        35,
        arm: const Limb.at(12, 37, 31, 37),
        leg: feetAt(25),
        hand: bend,
      ),
  ],
  gear: [
    const Beam(Pt(-14, 17.5), Pt(12, 17.5), width: 4),
    const Beam(Pt(-10, 17), Pt(-10, 0), width: 2),
    const Beam(Pt(8, 17), Pt(8, 0), width: 2),
    gear,
  ],
);

List<Gear> _pushdownGear() => [...tower(24, 116), cableFrom(24, 116)];

final Map<String, Demo> armDemos = {
  'ex_barbell_bicep_curl': _curl(const [Disc(Pt.on(Joint.hand), 8)]),
  'ex_ez_bar_curl': _curl(const [smallPlate]),
  'ex_barbell_reverse_curl': _curl(const [Disc(Pt.on(Joint.hand), 8)]),
  'ex_dumbbell_bicep_curl': _curl(const [farDumbbell, dumbbell]),
  'ex_dumbbell_hammer_curl': _curl(const [
    Dumbbell(Pt.on(Joint.hand), isHammer: true),
  ]),
  'ex_ez_bar_preacher_curl': _hinge(50, 58, 168, const [
    ..._preacherBench,
    smallPlate,
  ], pose: _preacher),
  'ex_machine_preacher_curl': _hinge(50, 58, 168, const [
    ..._preacherBench,
    Beam(Pt.on(Joint.elbow), Pt.on(Joint.hand), width: 2.4, isInFront: true),
    Disc(Pt.on(Joint.elbow), 4, tone: Tone.frame),
    Beam(Pt(13, 45), Pt(40, 30), width: 3),
    Beam(Pt(40, 0), Pt(40, 90), width: 5),
    bareBar,
  ], pose: _preacher),
  'ex_dumbbell_incline_curl': _hinge(
    0,
    4,
    138,
    [...bench(0, 27, -42), dumbbell],
    upperEnd: 8,
    pose: (arm) => Pose(0, 27, -42, arm: arm, leg: feetAt(24)),
  ),
  'ex_dumbbell_concentration_curl': _hinge(
    4,
    4,
    138,
    const [
      Beam(Pt(-14, 17.5), Pt(10, 17.5), width: 4),
      Beam(Pt(-10, 17), Pt(-10, 0), width: 2),
      Beam(Pt(6, 17), Pt(6, 0), width: 2),
      dumbbell,
    ],
    pose:
        (arm) => Pose(
          0,
          27,
          42,
          arm: arm,
          farArm: const Limb.to(28, 32),
          leg: const Limb.to(20, 3),
          farLeg: const Limb.to(28, 3),
        ),
  ),
  'ex_cable_bicep_curl': _curl([...tower(30, 6), cableFrom(30, 6), bareBar]),
  'ex_band_bicep_curl': _curl(const [
    Beam(
      Pt(2, 1),
      Pt.on(Joint.hand),
      width: 2,
      tone: Tone.band,
      isInFront: true,
    ),
  ]),
  'ex_suspension_bicep_curl': Demo(
    [
      line(26, 4, -42, arm: const Limb.aim(108, 112), foot: 125),
      line(26, 4, -26, arm: const Limb.aim(100, 215), foot: 115),
    ],
    gear: const [
      Beam(Pt(42, 122), Pt.on(Joint.hand), tone: Tone.cable, isInFront: true),
      Beam(Pt(28, 122), Pt(56, 122), width: 3),
    ],
  ),
  'ex_ez_bar_skullcrusher': _hinge(188, 184, 282, [
    ...bench(0, 29, -90),
    smallPlate,
  ], pose: (arm) => Pose(0, 29, -90, arm: arm, leg: feetAt(24))),
  'ex_dumbbell_overhead_triceps_extension': _hinge(170, 182, 318, const [
    Dumbbell(Pt.on(Joint.hand, 0, 3), angle: 90),
  ]),
  'ex_dumbbell_triceps_kickback': _hinge(
    -72,
    2,
    -74,
    const [Dumbbell(Pt.on(Joint.hand), isHammer: true)],
    pose:
        (arm) => Pose(
          -14,
          45,
          66,
          arm: arm,
          farArm: const Limb.to(18, 32),
          leg: const Limb.to(-8, 3),
          farLeg: const Limb.to(12, 3),
        ),
  ),
  'ex_cable_triceps_pushdown': _hinge(4, 112, 10, [
    ..._pushdownGear(),
    bareBar,
  ], pose: (arm) => Pose(-2, 52, 6, arm: arm)),
  'ex_cable_rope_pushdown': _hinge(4, 112, 0, [
    ..._pushdownGear(),
    const Beam(
      Pt.on(Joint.hand, 0, 6),
      Pt.on(Joint.hand, 0, -4),
      width: 2.6,
      tone: Tone.weight,
      isInFront: true,
    ),
  ], pose: (arm) => Pose(-2, 52, 6, arm: arm)),
  'ex_cable_overhead_triceps_extension': _hinge(
    138,
    262,
    140,
    [
      const Beam(Pt(-45, 0), Pt(-45, 118), width: 5),
      cableFrom(-41, 104),
      bareBar,
    ],
    pose:
        (arm) => Pose(
          0,
          48,
          25,
          arm: arm,
          leg: const Limb.to(14, 3),
          farLeg: const Limb.to(-18, 6),
          farFoot: 60,
        ),
  ),
  'ex_machine_triceps_extension': _hinge(55, 170, 50, const [
    ..._preacherBench,
    Beam(Pt.on(Joint.elbow), Pt.on(Joint.hand), width: 2.4, isInFront: true),
    Disc(Pt.on(Joint.elbow), 4, tone: Tone.frame),
    Beam(Pt(13, 45), Pt(44, 30), width: 3),
    Beam(Pt(44, 0), Pt(44, 90), width: 5),
    bareBar,
  ], pose: _preacher),
  'ex_machine_seated_dip': Demo(
    [
      for (final y in [42.0, 24.0])
        Pose(0, 27, 2, arm: Limb.to(5, y), leg: feetAt(25)),
    ],
    gear: [
      ...bench(0, 27, 0),
      const Beam(Pt(-28, 0), Pt(-28, 70), width: 4),
      const Beam(
        Pt(-28, 40),
        Pt.on(Joint.hand, 4),
        width: 2.6,
        isInFront: true,
      ),
      bareBar,
    ],
  ),
  'ex_suspension_triceps_extension': Demo(
    [
      line(-38, 8, 42, arm: const Limb.aim(108, 110), foot: 45),
      line(-38, 8, 60, arm: const Limb.aim(128, 205), foot: 25),
    ],
    gear: const [
      Beam(Pt(46, 124), Pt.on(Joint.hand), tone: Tone.cable, isInFront: true),
      Beam(Pt(32, 124), Pt(60, 124), width: 3),
    ],
  ),
  'ex_barbell_wrist_curl': _wristCurl(smallPlate, -50, 55),
  'ex_dumbbell_reverse_wrist_curl': _wristCurl(dumbbell, -50, 45),
  'ex_plate_pinch_hold': const Demo(
    [stand],
    gear: [Disc(Pt.on(Joint.hand, 0, -9), 9)],
  ),
  'ex_dead_hang': const Demo(
    [Pose(0, 58, 0, arm: Limb.to(14, 122), leg: Limb.aim(1, 1))],
    gear: [
      Beam(Pt(-34, 122), Pt(34, 122), width: 2.6),
      Beam(Pt(-34, 122), Pt(-34, 0), width: 2.6),
      Beam(Pt(34, 122), Pt(34, 0), width: 2.6),
    ],
    isFront: true,
  ),
  'ex_wrist_roller': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.aim(86, 88), hand: -35),
      Pose(0, 52, 0, arm: Limb.aim(86, 88), hand: 35),
    ],
    gear: [
      Beam(
        Pt.on(Joint.hand),
        Pt.on(Joint.hand, 0, -48, 0, -16),
        width: 1.2,
        tone: Tone.cable,
      ),
      Disc(Pt.on(Joint.hand, 0, -54, 0, -22), 7),
      bareBar,
    ],
  ),
};
