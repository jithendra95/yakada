import 'figure.dart';
import 'shapes.dart';

/// A press on a bench that leans at [torso] degrees. The elbows point to the
/// viewer, so the arms look shorter at the bottom.
Demo _benchPress(
  double torso,
  List<Gear> gear, {
  double hipY = 29,
  bool tucked = false,
  bool hasBench = true,
  Limb leg = const Limb.to(24, 3),
}) {
  final sx = Bones.torso * sinOf(torso);
  final sy = hipY + Bones.torso * cosOf(torso);
  Pose pose(Limb arm) => Pose(0, hipY, torso, arm: arm, leg: leg);
  return Demo(
    [
      pose(Limb.at(sx + 1, sy + 17, sx + 1, sy + 35)),
      pose(
        tucked
            ? Limb.to(sx + 9, sy + 11)
            : Limb.at(sx + 5, sy - (hasBench ? 6 : 4), sx + 5, sy + 12),
      ),
    ],
    gear: [if (hasBench) ...bench(0, hipY, torso), ...gear],
  );
}

/// From straight arms to the chest near the floor. [ankleY] and the angles set
/// how high the feet and the hands are.
Demo _pushUp(
  double ankleY,
  double high,
  double low,
  double handX,
  double handY, {
  List<Gear> gear = const [],
}) => Demo([
  for (final t in [high, low])
    line(-45, ankleY, t, arm: Limb.to(handX, handY), foot: 20),
], gear: gear);

Demo _dip(
  double leanHigh,
  double leanLow, {
  Limb leg = const Limb.aim(-10, -75),
  List<Gear> gear = const [_dipBar, _dipPost],
}) => Demo([
  fromShoulder(2, 84, leanHigh, arm: const Limb.to(0, 50), leg: leg),
  fromShoulder(
    leanLow > 15 ? 8 : 4,
    66,
    leanLow,
    arm: const Limb.to(0, 50),
    leg: leg,
  ),
], gear: gear);

const _dipBar = Beam(Pt(-16, 47), Pt(14, 47), width: 3);
const _dipPost = Beam(Pt(-16, 47), Pt(-16, 0), width: 3);

/// Arms that open and close in front of the chest, in front view.
Demo _fly(
  Pose Function(Limb arm) pose,
  Limb open,
  Limb closed,
  List<Gear> gear, {
  bool floor = true,
}) => Demo([pose(open), pose(closed)], gear: gear, isFront: true, floor: floor);

Pose _standing(Limb arm) => Pose(0, 52, 0, arm: arm, leg: const Limb.to(8, 3));

List<Gear> _cables(double y) => [
  for (final (side, hand) in [(-1, Joint.farHand), (1, Joint.hand)]) ...[
    Beam(Pt(side * 58, 0), Pt(side * 58, 112), width: 4),
    Beam(Pt(side * 55, y), Pt.on(hand), width: 1.2, tone: Tone.cable),
  ],
];

const _slab = Beam(
  Pt.on(Joint.back, 4, 1),
  Pt.on(Joint.back, -13, -4),
  width: 4,
  tone: Tone.weight,
);

final Map<String, Demo> pressDemos = {
  'ex_barbell_bench_press': _benchPress(-90, [plate]),
  'ex_barbell_incline_bench_press': _benchPress(-60, [plate]),
  'ex_barbell_decline_bench_press': _benchPress(
    -106,
    [plate],
    hipY: 40,
    leg: const Limb.aim(72, -5),
  ),
  'ex_barbell_close_grip_bench_press': _benchPress(-90, [plate], tucked: true),
  'ex_barbell_floor_press': _benchPress(
    -90,
    [plate],
    hipY: 8,
    hasBench: false,
    leg: const Limb.to(28, 3),
  ),
  'ex_dumbbell_bench_press': _benchPress(-90, [dumbbell]),
  'ex_dumbbell_incline_bench_press': _benchPress(-60, [dumbbell]),
  'ex_smith_machine_bench_press': _benchPress(-90, [
    const Beam(Pt(-26, 0), Pt(-26, 92), width: 2.5),
    plate,
  ]),
  // Seen from above.
  'ex_dumbbell_chest_fly': _fly(
    (arm) => Pose(0, 50, 0, arm: arm, leg: const Limb.at(7, 27, 8, 22)),
    const Limb.aim(82, 96),
    const Limb.at(14, 83, 4, 82),
    const [
      Beam(Pt(0, 44), Pt(0, 98), width: 15),
      Dumbbell(Pt.on(Joint.hand), angle: 90),
      Dumbbell(Pt.on(Joint.farHand), angle: 90),
    ],
    floor: false,
  ),
  'ex_dumbbell_pullover': Demo(
    [
      for (final a in [185.0, 255.0])
        Pose(0, 29, -90, arm: Limb.aim(a, a + 5), leg: feetAt(24)),
    ],
    gear: [...bench(0, 29, -90), const Dumbbell(Pt.on(Joint.hand), angle: 90)],
  ),
  'ex_machine_chest_press': Demo(
    [
      for (final x in [13.0, 31.0])
        Pose(0, 27, -5, arm: Limb.to(x, 51), leg: feetAt(24)),
    ],
    gear: [
      ...bench(0, 27, -5),
      const Beam(Pt(-18, 0), Pt(-18, 98), width: 4),
      const Beam(Pt(-18, 98), Pt(20, 98), width: 3),
      const Beam(Pt(20, 98), Pt.on(Joint.hand), width: 2.4),
      bareBar,
    ],
  ),
  'ex_machine_incline_chest_press': Demo(
    [
      for (final (x, y) in [(3.0, 60.0), (13.0, 79.0)])
        Pose(0, 27, -25, arm: Limb.to(x, y), leg: feetAt(24)),
    ],
    gear: [
      ...bench(0, 27, -25),
      const Beam(Pt(-34, 0), Pt(-34, 70), width: 4),
      const Beam(Pt(-34, 70), Pt.on(Joint.hand), width: 2.4),
      bareBar,
    ],
  ),
  'ex_machine_pec_deck': _fly(
    (arm) => Pose(0, 28, 0, arm: arm, leg: const Limb.at(9, 24, 11, 3)),
    const Limb.aim(92, 178),
    const Limb.at(7, 56, 6, 74),
    const [
      Beam(Pt(0, 18), Pt(0, 74), width: 15),
      Beam(Pt(0, 100), Pt.on(Joint.hand), width: 2.4),
      Beam(Pt(0, 100), Pt.on(Joint.farHand), width: 2.4),
      Beam(Pt.on(Joint.elbow), Pt.on(Joint.hand), width: 10),
    ],
  ),
  'ex_cable_chest_fly': _fly(
    _standing,
    const Limb.aim(88, 98),
    const Limb.at(15, 70, 4, 64),
    _cables(100),
  ),
  'ex_cable_low_to_high_fly': _fly(
    _standing,
    const Limb.aim(32, 40),
    const Limb.at(16, 82, 4, 90),
    _cables(6),
  ),
  'ex_plate_svend_press': Demo(
    [
      for (final x in [12.0, 33.0]) Pose(0, 52, 0, arm: Limb.to(x, 75)),
    ],
    gear: const [
      Beam(
        Pt.on(Joint.hand, 0, -7),
        Pt.on(Joint.hand, 0, 7),
        width: 3.4,
        tone: Tone.weight,
        isInFront: true,
      ),
    ],
  ),
  'ex_push_up': _pushUp(8, 69, 86, 30, 3),
  'ex_diamond_push_up': _pushUp(8, 69, 86, 24, 3),
  'ex_weighted_push_up': _pushUp(8, 69, 86, 30, 3, gear: const [_slab]),
  'ex_incline_push_up': _pushUp(
    8,
    51,
    64,
    20,
    25,
    gear: const [
      Beam(Pt(12, 20), Pt(42, 20), width: 4),
      Beam(Pt(16, 20), Pt(16, 0), width: 2),
      Beam(Pt(38, 20), Pt(38, 0), width: 2),
    ],
  ),
  'ex_decline_push_up': _pushUp(
    30,
    86,
    101,
    33,
    3,
    gear: const [
      Beam(Pt(-66, 20), Pt(-38, 20), width: 4),
      Beam(Pt(-62, 20), Pt(-62, 0), width: 2),
      Beam(Pt(-42, 20), Pt(-42, 0), width: 2),
    ],
  ),
  'ex_suspension_push_up': _pushUp(
    8,
    55,
    69,
    24,
    20,
    gear: const [
      Beam(Pt(27, 106), Pt.on(Joint.hand), tone: Tone.cable, isInFront: true),
      Beam(Pt(12, 106), Pt(42, 106), width: 3),
    ],
  ),
  'ex_chest_dip': _dip(14, 32),
  'ex_triceps_dip': Demo(
    [
      for (final y in [100.0, 83.0])
        fromShoulder(
          y > 90 ? 2 : 4,
          y,
          y > 90 ? 0 : 4,
          arm: const Limb.to(0, 66),
          leg: const Limb.aim(3, -3),
          foot: 50,
        ),
    ],
    gear: const [
      Beam(Pt(-16, 63), Pt(14, 63), width: 3),
      Beam(Pt(-16, 63), Pt(-16, 0), width: 3),
    ],
  ),
  'ex_weighted_dip': _dip(
    10,
    26,
    gear: const [
      _dipBar,
      _dipPost,
      Beam(Pt.on(Joint.hip, 5), Pt.on(Joint.hip, 7, -20), tone: Tone.cable),
      Disc(Pt.on(Joint.hip, 7, -22), 7),
    ],
  ),
  'ex_machine_assisted_dip': _dip(
    8,
    18,
    leg: const Limb.aim(4, -88),
    gear: const [
      _dipBar,
      Beam(Pt.on(Joint.knee, 4, -6), Pt.on(Joint.knee, -20, -6), width: 4),
      Beam(Pt.on(Joint.knee, -12, -6), Pt(-34, 6), width: 3),
      Beam(Pt(-34, 0), Pt(-34, 112), width: 4),
      Beam(Pt(-34, 47), Pt(-16, 47), width: 3),
    ],
  ),
  'ex_ring_dip': _dip(
    8,
    22,
    gear: const [
      Beam(Pt(0, 124), Pt.on(Joint.hand, 0, 3), tone: Tone.cable),
      Disc(Pt.on(Joint.hand, 0, -1), 5),
    ],
  ),
  'ex_bench_dip': Demo(
    [
      fromShoulder(
        4,
        59,
        4,
        arm: const Limb.to(-3, 25),
        leg: const Limb.to(46, 5),
        foot: 165,
      ),
      fromShoulder(
        6,
        43,
        4,
        arm: const Limb.to(-3, 25),
        leg: const Limb.to(46, 5),
        foot: 165,
      ),
    ],
    gear: const [
      Beam(Pt(-32, 20), Pt(-5, 20), width: 4),
      Beam(Pt(-29, 20), Pt(-29, 0), width: 2),
      Beam(Pt(-8, 20), Pt(-8, 0), width: 2),
    ],
  ),
};
