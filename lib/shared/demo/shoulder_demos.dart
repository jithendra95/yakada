import 'figure.dart';
import 'shapes.dart';

/// A press in front view. [y] is the height of the hips.
Demo _frontPress(
  double y,
  List<Limb> Function(double shoulderY) arms,
  List<Gear> gear, {
  Limb? farArm,
}) {
  final isSeated = y < 40;
  return Demo(
    [
      for (final arm in arms(y + Bones.torso))
        Pose(
          0,
          y,
          0,
          arm: arm,
          farArm: farArm,
          leg: isSeated ? const Limb.at(9, 25, 11, 3) : const Limb.to(8, 3),
        ),
    ],
    gear: [
      if (isSeated) ...const [
        Beam(Pt(0, 20), Pt(0, 66), width: 16),
        Beam(Pt(-12, 17), Pt(12, 17), width: 5),
        Beam(Pt(0, 15), Pt(0, 0), width: 3),
      ],
      ...gear,
    ],
    isFront: true,
  );
}

List<Limb> _barPress(double s) => [
  Limb.at(15, s - 14, 14, s + 3),
  Limb.at(12, s + 17, 14, s + 35),
];
List<Limb> _dumbbellPress(double s) => [
  Limb.at(24, s - 9, 23, s + 9),
  Limb.at(13, s + 17, 11, s + 35),
];
const _twoDumbbells = [
  Dumbbell(Pt.on(Joint.hand), angle: 0),
  Dumbbell(Pt.on(Joint.farHand), angle: 0),
];
const _twoEnds = [Dumbbell(Pt.on(Joint.hand)), Dumbbell(Pt.on(Joint.farHand))];

Pose _handstand(double shoulderY) => Pose(
  0,
  shoulderY + Bones.torso,
  180,
  arm: const Limb.to(-3, 3),
  leg: const Limb.aim(180, 180),
  foot: 200,
);

const _wall = Beam(Pt(10, 0), Pt(10, 124), width: 3);

final Map<String, Demo> shoulderDemos = {
  'ex_barbell_overhead_press': _frontPress(52, _barPress, const [barFront]),
  'ex_barbell_seated_overhead_press': _frontPress(28, _barPress, const [
    barFront,
  ]),
  'ex_barbell_push_press': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.to(9, 84)),
      Pose(-4, 44, 2, arm: Limb.to(7, 76)),
      Pose(0, 52, 0, arm: Limb.to(3, 117)),
    ],
    gear: [plate],
    stepMs: 700,
  ),
  'ex_barbell_landmine_press': const Demo(
    [
      Pose(0, 51, 8, arm: Limb.to(17, 78), farArm: Limb.aim(5, 10)),
      Pose(2, 51, 10, arm: Limb.to(37, 90), farArm: Limb.aim(5, 10)),
    ],
    gear: [
      Beam(
        Pt(86, 3),
        Pt.on(Joint.hand, -3, 5),
        width: 2,
        tone: Tone.weight,
        isInFront: true,
      ),
      Disc(Pt.on(Joint.hand, 5, -8), 7),
    ],
  ),
  'ex_dumbbell_overhead_press': _frontPress(52, _dumbbellPress, _twoDumbbells),
  'ex_dumbbell_seated_shoulder_press': _frontPress(
    28,
    _dumbbellPress,
    _twoDumbbells,
  ),
  'ex_dumbbell_arnold_press': _frontPress(
    28,
    (s) => [
      Limb.at(10, s - 14, 8, s + 3),
      Limb.at(25, s - 6, 24, s + 12),
      Limb.at(13, s + 17, 11, s + 35),
    ],
    _twoDumbbells,
  ),
  'ex_machine_shoulder_press': Demo(
    [
      for (final y in [64.0, 91.0])
        Pose(0, 27, -5, arm: Limb.to(6, y), leg: feetAt(24)),
    ],
    gear: [
      ...bench(0, 27, -5),
      const Beam(Pt(-30, 0), Pt(-30, 80), width: 4),
      const Beam(Pt(-30, 72), Pt.on(Joint.hand), width: 2.4),
      bareBar,
    ],
  ),
  'ex_kettlebell_overhead_press': _frontPress(
    52,
    (s) => [Limb.at(14, s - 15, 11, s + 2), Limb.at(12, s + 17, 11, s + 35)],
    const [Kettlebell(Pt.on(Joint.hand), angle: 60)],
    farArm: onHip,
  ),
  'ex_dumbbell_lateral_raise': _frontPress(
    52,
    (s) => const [Limb.aim(6, 12), Limb.aim(86, 90)],
    _twoEnds,
  ),
  'ex_cable_lateral_raise': _frontPress(
    52,
    (s) => const [Limb.aim(4, -12), Limb.aim(86, 90)],
    [const Beam(Pt(-42, 0), Pt(-42, 112), width: 4), cableFrom(-39, 6)],
    farArm: onHip,
  ),
  'ex_machine_lateral_raise':
      _frontPress(28, (s) => const [Limb.aim(8, 30), Limb.aim(86, 100)], const [
        Beam(Pt(-20, 66), Pt(20, 66), width: 3),
        Beam(Pt.on(Joint.elbow, 0, 0), Pt.on(Joint.shoulder, 3, 0), width: 11),
        Beam(Pt(0, 66), Pt(0, 98), width: 4),
      ]),
  'ex_dumbbell_front_raise': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.aim(4, 10)),
      Pose(0, 52, 0, arm: Limb.aim(88, 92)),
    ],
    gear: [dumbbell],
  ),
  'ex_plate_front_raise': const Demo(
    [
      Pose(0, 52, 0, arm: Limb.aim(6, 12)),
      Pose(0, 52, 0, arm: Limb.aim(88, 92)),
    ],
    gear: [Disc(Pt.on(Joint.hand, 4), 8)],
  ),
  // Bent over towards the viewer.
  'ex_dumbbell_rear_delt_fly': Demo(
    [
      for (final arm in const [Limb.aim(-4, -6), Limb.aim(84, 92)])
        Pose(0, 50, 0, length: 0.55, arm: arm, leg: const Limb.to(9, 3)),
    ],
    gear: _twoEnds,
    isFront: true,
  ),
  'ex_machine_rear_delt_fly': _frontPress(
    28,
    (s) => [Limb.at(13, s - 3, 7, s - 1), const Limb.aim(88, 92)],
    const [
      Beam(Pt(0, 66), Pt(0, 98), width: 4),
      Beam(Pt(0, 96), Pt.on(Joint.hand), width: 2.4),
      Beam(Pt(0, 96), Pt.on(Joint.farHand), width: 2.4),
    ],
  ),
  'ex_cable_external_rotation': _frontPress(
    52,
    (s) => const [Limb.at(11, 65, -4, 66), Limb.at(11, 65, 28, 68)],
    [const Beam(Pt(-46, 0), Pt(-46, 112), width: 4), cableFrom(-43, 67)],
    farArm: onHip,
  ),
  'ex_handstand_push_up': Demo(
    [_handstand(38), _handstand(21)],
    gear: const [_wall],
  ),
  'ex_band_assisted_handstand_push_up': Demo(
    [_handstand(38), _handstand(21)],
    gear: const [
      Beam(Pt(-26, 128), Pt(26, 128), width: 3),
      Beam(
        Pt(0, 128),
        Pt.on(Joint.hip, -7, 0),
        width: 2,
        tone: Tone.band,
        isInFront: true,
      ),
      Beam(
        Pt(0, 128),
        Pt.on(Joint.hip, 7, 0),
        width: 2,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
  ),
  // The chest faces the wall.
  'ex_wall_handstand_hold': const Demo(
    [Pose(0, 68, 180, arm: Limb.to(-1, 3), leg: Limb.aim(180, 183), foot: 185)],
    gear: [Beam(Pt(-10, 0), Pt(-10, 124), width: 3)],
  ),
  'ex_pike_push_up': const Demo([
    Pose(
      -12,
      49,
      132,
      arm: Limb.at(21, 16, 32, 3),
      leg: Limb.to(-38, 8),
      foot: 30,
    ),
    Pose(
      -2,
      41,
      128,
      arm: Limb.at(29, 18, 32, 3),
      leg: Limb.to(-38, 8),
      foot: 30,
    ),
  ]),
};
