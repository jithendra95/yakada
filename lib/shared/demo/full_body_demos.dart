import 'figure.dart';
import 'shapes.dart';

const _floorPull = Pose(-16, 33, 62, arm: Limb.to(9, 12));

/// On the toes with the bar at the hips.
const _extension = Pose(
  2,
  57,
  -4,
  arm: Limb.to(7, 58),
  leg: Limb.to(2, 9),
  foot: 45,
  shrug: 4,
);
final _rack = Pose(-7, 45, 6, arm: holdOnFront(6));
final _standRack = Pose(0, 52, 0, arm: holdOnFront(0));
const _overhead = Pose(0, 52, 0, arm: Limb.to(2, 117));

/// Four positions of a walk: step, pass, step, pass.
List<Pose> gait({
  double lean = 2,
  double hipY = 50.5,
  double stride = 15,
  double slope = 0,
  Limb? arm,
  Limb? farArm,
}) {
  Limb at(double x, double y) => Limb.to(x, y + 3 + x * slope);
  final front = at(stride, 0), back = at(-stride - 1, 4);
  final under = at(0, 0), swing = at(-4, 8);
  const fore = Limb.aim(22, 40), aft = Limb.aim(-24, -8);
  const mid = Limb.aim(0, 15);
  Pose pose(
    Limb near,
    Limb far,
    Limb nearArm,
    Limb otherArm,
    double a,
    double b,
  ) => Pose(
    0,
    hipY,
    lean,
    leg: near,
    farLeg: far,
    arm: arm ?? nearArm,
    farArm: farArm ?? arm ?? otherArm,
    foot: a,
    farFoot: b,
  );
  return [
    pose(front, back, aft, fore, 100, 50),
    pose(under, swing, mid, mid, 90, 60),
    pose(back, front, fore, aft, 50, 100),
    pose(swing, under, mid, mid, 60, 90),
  ];
}

Demo _carry(List<Gear> gear, {Limb arm = straightArms, Limb? farArm}) =>
    Demo(gait(arm: arm, farArm: farArm, stride: 12), gear: gear, isCycle: true);

final Map<String, Demo> fullBodyDemos = {
  'ex_barbell_power_clean': Demo(
    [_floorPull, _extension, _rack, _standRack],
    gear: const [plate],
    stepMs: 650,
  ),
  'ex_barbell_clean_and_jerk': Demo(
    [
      _floorPull,
      _extension,
      _rack,
      _standRack,
      const Pose(
        0,
        44,
        0,
        arm: Limb.to(2, 109),
        leg: Limb.to(20, 3),
        farLeg: Limb.to(-22, 8),
        farFoot: 45,
      ),
      _overhead,
    ],
    gear: const [plate],
    stepMs: 650,
  ),
  'ex_barbell_power_snatch': const Demo(
    [_floorPull, _extension, Pose(-9, 43, 14, arm: Limb.to(0, 107)), _overhead],
    gear: [plate],
    stepMs: 650,
  ),
  'ex_barbell_thruster': Demo(
    [Pose(-14, 25, 16, arm: holdOnFront(16)), _standRack, _overhead],
    gear: const [plate],
    stepMs: 750,
  ),
  'ex_dumbbell_snatch': const Demo(
    [
      Pose(-16, 32, 60, arm: Limb.to(8, 13), farArm: Limb.aim(-20, 10)),
      Pose(
        2,
        57,
        0,
        arm: Limb.to(8, 74),
        farArm: Limb.aim(-10, 5),
        leg: Limb.to(2, 9),
        foot: 45,
      ),
      Pose(0, 52, 0, arm: Limb.to(1, 117), farArm: Limb.aim(5, 12)),
    ],
    gear: [dumbbellAlong],
    stepMs: 750,
  ),
  'ex_kettlebell_clean_and_press': const Demo(
    [
      Pose(-16, 34, 62, arm: Limb.to(6, 14), farArm: Limb.aim(-20, 10)),
      Pose(0, 52, 0, arm: Limb.aim(8, 162), farArm: Limb.aim(5, 12)),
      Pose(0, 52, 0, arm: Limb.to(1, 117), farArm: Limb.aim(5, 12)),
    ],
    gear: [Kettlebell(Pt.on(Joint.hand), angle2: -40)],
    stepMs: 900,
  ),
  'ex_kettlebell_turkish_get_up': const Demo(
    [
      Pose(
        0,
        8,
        -90,
        arm: Limb.aim(180, 180),
        farArm: Limb.at(-15, 5, -2, 4),
        leg: Limb.to(27, 3),
        farLeg: Limb.to(48.8, 10),
        farFoot: 150,
      ),
      Pose(
        0,
        9,
        -28,
        arm: Limb.aim(182, 180),
        farArm: Limb.at(-24, 20, -32, 3),
        leg: Limb.to(27, 3),
        farLeg: Limb.to(48.8, 10),
        farFoot: 150,
      ),
      Pose(
        0,
        29,
        0,
        arm: Limb.aim(180, 180),
        farArm: Limb.aim(5, 25),
        leg: Limb.to(25, 3),
        farLeg: Limb.to(-24.5, 5.7),
        farFoot: 20,
      ),
      Pose(
        8,
        52,
        0,
        arm: Limb.aim(180, 180),
        farArm: Limb.aim(5, 25),
        leg: Limb.to(10, 3),
        farLeg: Limb.to(8, 3),
      ),
    ],
    gear: [Kettlebell(Pt.on(Joint.hand), angle: -30)],
    stepMs: 1000,
  ),
  'ex_burpee': const Demo([
    Pose(0, 66, 0, arm: Limb.aim(168, 172), leg: Limb.aim(2, -4), foot: 30),
    Pose(-14, 24, 68, arm: Limb.to(18, 3), leg: Limb.to(-4, 5)),
    Pose(-11.3, 25.6, 69, arm: Limb.to(18, 3), leg: Limb.to(-57, 8), foot: 20),
    Pose(-8.2, 11.4, 86, arm: Limb.to(18, 3), leg: Limb.to(-57, 8), foot: 20),
  ], stepMs: 550),
  'ex_wall_ball': const Demo(
    [
      Pose(-14, 26, 18, arm: Limb.aim(20, 140)),
      Pose(0, 53, 0, arm: Limb.aim(150, 158)),
    ],
    gear: [
      Beam(Pt(48, 0), Pt(48, 142), width: 3),
      Disc(Pt.on(Joint.hand, 5, 3, 14, 16), 7),
    ],
    stepMs: 800,
  ),
  'ex_medicine_ball_slam': const Demo(
    [
      Pose(0, 56, -4, arm: Limb.aim(172, 188), leg: Limb.to(1, 8), foot: 50),
      Pose(-15, 36, 62, arm: Limb.to(18, 17)),
    ],
    gear: [Disc(Pt.on(Joint.hand, 3, -2), 7)],
    stepMs: 650,
  ),
  'ex_battle_ropes': const Demo(
    [
      Pose(-12, 42, 28, arm: Limb.aim(45, 115), farArm: Limb.aim(20, 55)),
      Pose(-12, 42, 28, arm: Limb.aim(20, 55), farArm: Limb.aim(45, 115)),
    ],
    gear: [
      Beam(
        Pt.on(Joint.farHand),
        Pt(92, 3),
        width: 2.6,
        tone: Tone.cable,
        sag: 14,
        sag2: -8,
      ),
      Beam(
        Pt.on(Joint.hand),
        Pt(92, 3),
        width: 2.6,
        tone: Tone.weight,
        sag: -8,
        sag2: 14,
        isInFront: true,
      ),
    ],
    stepMs: 320,
  ),
  'ex_dumbbell_farmers_walk': _carry(const [farDumbbellAlong, dumbbellAlong]),
  'ex_kettlebell_farmers_walk': _carry(const [
    Kettlebell(Pt.on(Joint.farHand), isInFront: false),
    Kettlebell(Pt.on(Joint.hand)),
  ]),
  'ex_kettlebell_suitcase_carry': _carry(const [
    Kettlebell(Pt.on(Joint.hand)),
  ], farArm: const Limb.aim(30, 60)),
  'ex_dumbbell_overhead_carry': _carry(const [
    farDumbbellAlong,
    dumbbellAlong,
  ], arm: const Limb.aim(178, 180)),
  'ex_sandbag_carry': _carry(const [
    Beam(
      Pt.on(Joint.chest, 4, 0),
      Pt.on(Joint.chest, 5, -14),
      width: 17,
      tone: Tone.weight,
    ),
  ], arm: const Limb.aim(28, 82)),
  'ex_sled_push': Demo(
    gait(lean: 52, hipY: 41, stride: 17, arm: const Limb.to(52, 48)),
    gear: const [
      Beam(Pt(44, 3), Pt(88, 3), width: 5),
      Beam(Pt(53, 3), Pt(53, 58), width: 3),
      Beam(
        Pt(62, 11),
        Pt(82, 11),
        width: 11,
        tone: Tone.weight,
        isSquare: true,
      ),
    ],
    isCycle: true,
  ),
  // Walks backwards.
  'ex_sled_pull': Demo(
    gait(
      lean: -20,
      hipY: 46,
      stride: 13,
      arm: const Limb.aim(68, 72),
    ).reversed.toList(),
    gear: const [
      Beam(Pt(62, 3), Pt(100, 3), width: 5),
      Beam(
        Pt(70, 11),
        Pt(92, 11),
        width: 11,
        tone: Tone.weight,
        isSquare: true,
      ),
      Beam(Pt.on(Joint.hand), Pt(62, 5), tone: Tone.cable, isInFront: true),
    ],
    isCycle: true,
  ),
};
