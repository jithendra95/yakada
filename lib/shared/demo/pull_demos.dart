import 'figure.dart';
import 'shapes.dart';

const _bar = Beam(Pt(-38, 122), Pt(38, 122), width: 2.6);
const _posts = [
  _bar,
  Beam(Pt(-38, 122), Pt(-38, 0), width: 2.6),
  Beam(Pt(38, 122), Pt(38, 0), width: 2.6),
];

/// A pull-up in front view, with the hands [grip] from the middle.
Demo _pullUp(double grip, double hangY, {List<Gear> gear = const []}) => Demo(
  [
    for (final y in [hangY, 79.0])
      Pose(0, y, 0, arm: Limb.to(grip, 122), leg: const Limb.aim(1, 1)),
  ],
  gear: [..._posts, ...gear],
  isFront: true,
);

const _sideBar = Disc(Pt(2, 122), 2, isRing: false);

/// Standing or sitting still while the arms pull a handle.
Demo _pull(
  Pose Function(Limb arm) start,
  Limb from,
  Limb to,
  List<Gear> gear, {
  Pose Function(Limb arm)? end,
}) => Demo([start(from), (end ?? start)(to)], gear: gear);

Pose _seated(Limb arm) => Pose(0, 27, -5, arm: arm, leg: feetAt(25));

List<Gear> get _pulldown => [
  const Beam(Pt(-12, 17.5), Pt(10, 17.5), width: 4),
  const Beam(Pt(0, 17), Pt(0, 0), width: 3),
  const Beam(Pt(14, 36), Pt(24, 36), width: 5),
  const Beam(Pt(34, 0), Pt(34, 126), width: 4),
  const Beam(Pt(34, 126), Pt(8, 126), width: 3),
  cableFrom(8, 126),
];

Demo _backExtension(List<Gear> gear) => Demo(
  [
    for (final t in [118.0, 45.0])
      Pose(
        2.6,
        46.6,
        t,
        arm: crossedArms(t),
        leg: const Limb.aim(-45, -45),
        foot: 45,
      ),
  ],
  gear: [
    const Beam(Pt(0, 31), Pt(9, 40), width: 6),
    const Beam(Pt(5, 34), Pt(5, 0), width: 3),
    const Beam(Pt(5, 12), Pt(-34, 5), width: 3),
    const Beam(Pt(-38, 17), Pt(-31, 22), width: 5),
    ...gear,
  ],
);

final Map<String, Demo> pullDemos = {
  'ex_pull_up': _pullUp(15, 58),
  'ex_wide_grip_pull_up': _pullUp(28, 63),
  'ex_weighted_pull_up': _pullUp(
    15,
    58,
    gear: const [
      Beam(
        Pt.on(Joint.hip),
        Pt.on(Joint.hip, 0, -20),
        tone: Tone.cable,
        isInFront: true,
      ),
      Disc(Pt.on(Joint.hip, 0, -24), 8),
    ],
  ),
  'ex_band_assisted_pull_up': _pullUp(
    15,
    58,
    gear: const [
      Beam(
        Pt(-4, 122),
        Pt.on(Joint.farFoot, 0, -3),
        tone: Tone.band,
        isInFront: true,
      ),
      Beam(
        Pt(4, 122),
        Pt.on(Joint.foot, 0, -3),
        tone: Tone.band,
        isInFront: true,
      ),
      Beam(
        Pt.on(Joint.farFoot, 0, -3),
        Pt.on(Joint.foot, 0, -3),
        tone: Tone.band,
        isInFront: true,
      ),
    ],
  ),
  'ex_chin_up': Demo(
    [
      fromShoulder(
        0,
        87,
        0,
        arm: const Limb.to(2, 122),
        leg: const Limb.aim(4, -20),
      ),
      fromShoulder(
        -6,
        109,
        -10,
        arm: const Limb.to(2, 122),
        leg: const Limb.aim(8, -20),
      ),
    ],
    gear: const [_sideBar],
  ),
  'ex_machine_assisted_pull_up': Demo(
    [
      for (final (x, y, t) in [(0.0, 87.0, 0.0), (-5.0, 108.0, -8.0)])
        fromShoulder(
          x,
          y,
          t,
          arm: const Limb.to(2, 122),
          leg: const Limb.aim(4, -88),
        ),
    ],
    gear: const [
      _sideBar,
      Beam(Pt.on(Joint.knee, 4, -6), Pt.on(Joint.knee, -20, -6), width: 4),
      Beam(Pt.on(Joint.knee, -12, -6), Pt(-34, 20), width: 3),
      Beam(Pt(-34, 0), Pt(-34, 122), width: 4),
      Beam(Pt(-34, 122), Pt(2, 122), width: 3),
    ],
  ),
  'ex_muscle_up': Demo(
    [
      fromShoulder(0, 87, 0, arm: const Limb.to(2, 122)),
      fromShoulder(
        -12,
        116,
        -14,
        arm: const Limb.to(2, 122),
        leg: const Limb.aim(18, 12),
      ),
      fromShoulder(3, 154, 8, arm: const Limb.to(2, 122)),
    ],
    gear: const [_sideBar],
  ),
  'ex_inverted_row': Demo(
    [
      for (final t in [-70.0, -53.0])
        line(45, 5, t, arm: const Limb.to(-16, 62), foot: 165),
    ],
    gear: const [
      Beam(Pt(-16, 62), Pt(-16, 0), width: 3),
      Disc(Pt(-16, 62), 2.4, isRing: false),
    ],
  ),
  'ex_suspension_row': Demo(
    [
      line(30, 4, -50, arm: const Limb.to(-6, 79), foot: 130),
      line(30, 4, -28, arm: const Limb.to(8, 68), foot: 118),
    ],
    gear: const [
      Beam(Pt(35, 118), Pt.on(Joint.hand), tone: Tone.cable, isInFront: true),
      Beam(Pt(20, 118), Pt(48, 118), width: 3),
    ],
  ),
  'ex_cable_lat_pulldown': Demo(
    [
      for (final y in [89.0, 63.0])
        Pose(0, 27, 0, arm: Limb.to(24, y), leg: const Limb.at(9, 25, 10, 3)),
    ],
    gear: const [
      Beam(Pt(-12, 17), Pt(12, 17), width: 5),
      Beam(Pt(0, 15), Pt(0, 0), width: 3),
      Beam(Pt(-18, 126), Pt(18, 126), width: 3),
      Beam(Pt(0, 126), Pt.on(Joint.hands), width: 1.2, tone: Tone.cable),
      BarFront(half: 31, plate: 0),
      Beam(Pt(-15, 32), Pt(15, 32), width: 5, isInFront: true),
    ],
    isFront: true,
  ),
  'ex_cable_close_grip_lat_pulldown': _pull(
    _seated,
    const Limb.to(6, 91),
    const Limb.to(8, 62),
    [
      ..._pulldown,
      const Beam(
        Pt.on(Joint.hand, -3),
        Pt.on(Joint.hand, 3),
        width: 3,
        tone: Tone.weight,
        isInFront: true,
      ),
    ],
    end: (arm) => Pose(0, 27, -15, arm: arm, leg: feetAt(25)),
  ),
  'ex_cable_reverse_grip_lat_pulldown': _pull(
    _seated,
    const Limb.to(6, 91),
    const Limb.to(9, 58),
    [..._pulldown, bareBar],
    end: (arm) => Pose(0, 27, -12, arm: arm, leg: feetAt(25)),
  ),
  'ex_cable_straight_arm_pulldown': _pull(
    (arm) => Pose(-6, 51, 20, arm: arm),
    const Limb.aim(122, 126),
    const Limb.aim(4, 8),
    [...tower(48, 112), cableFrom(48, 112), bareBar],
  ),
  'ex_barbell_bent_over_row': _pull(
    (arm) => Pose(-14, 45, 62, arm: arm),
    const Limb.to(12, 25),
    const Limb.to(4, 42),
    [plate],
  ),
  'ex_barbell_pendlay_row': _pull(
    (arm) => Pose(-16, 42, 82, arm: arm),
    const Limb.to(14, 12),
    const Limb.to(7, 33),
    [const Disc(Pt.on(Joint.hand), 11)],
  ),
  'ex_barbell_t_bar_row': _pull(
    (arm) => Pose(-14, 44, 52, arm: arm),
    const Limb.to(10, 29),
    const Limb.to(5, 44),
    const [
      Beam(
        Pt(-50, 3),
        Pt.on(Joint.hand, 18, 7),
        width: 2,
        tone: Tone.weight,
        isInFront: true,
      ),
      Disc(Pt.on(Joint.hand, 14, 5), 9),
    ],
  ),
  'ex_dumbbell_single_arm_row': _pull(
    (arm) => Pose(
      -8,
      47,
      76,
      arm: arm,
      farArm: const Limb.to(26, 23),
      leg: const Limb.to(-14, 3),
      farLeg: const Limb.aim(10, -90),
      farFoot: -90,
    ),
    const Limb.to(20, 20),
    const Limb.to(8, 44),
    const [
      Beam(Pt(-34, 16), Pt(36, 16), width: 4),
      Beam(Pt(-28, 16), Pt(-28, 0), width: 2),
      Beam(Pt(30, 16), Pt(30, 0), width: 2),
      dumbbellAlong,
    ],
  ),
  'ex_dumbbell_chest_supported_row': _pull(
    (arm) => Pose(-6, 36, 50, arm: arm, leg: const Limb.to(-37, 7), foot: 35),
    const Limb.to(18, 21),
    const Limb.to(7, 44),
    const [
      Beam(Pt(-1, 27), Pt(25, 49), width: 4),
      Beam(Pt(20, 44), Pt(30, 0), width: 2.4),
      Beam(Pt(2, 28), Pt(-6, 0), width: 2.4),
      dumbbellAlong,
      farDumbbellAlong,
    ],
  ),
  'ex_dumbbell_renegade_row': _pull(
    (arm) => line(-45, 8, 68, arm: arm, farArm: const Limb.to(31, 7), foot: 20),
    const Limb.to(28, 7),
    const Limb.to(12, 34),
    const [dumbbellAlong, farDumbbellAlong],
  ),
  'ex_kettlebell_gorilla_row': const Demo(
    [
      Pose(-16, 36, 76, arm: Limb.to(2, 36), farArm: Limb.to(17, 12)),
      Pose(-16, 36, 76, arm: Limb.to(13, 12), farArm: Limb.to(6, 36)),
    ],
    gear: [
      Kettlebell(Pt.on(Joint.hand)),
      Kettlebell(Pt.on(Joint.farHand), isInFront: false),
    ],
  ),
  'ex_cable_seated_row': _pull(
    (arm) => Pose(0, 16, 14, arm: arm, leg: const Limb.to(45, 14), foot: 165),
    const Limb.to(41, 37),
    const Limb.to(9, 33),
    [
      const Beam(Pt(-14, 6), Pt(12, 6), width: 5),
      const Beam(Pt(50, 4), Pt(50, 26), width: 3),
      ...tower(66, 32),
      cableFrom(66, 32),
      bareBar,
    ],
    end:
        (arm) =>
            Pose(0, 16, -8, arm: arm, leg: const Limb.to(45, 14), foot: 165),
  ),
  'ex_machine_seated_row': _pull(
    (arm) => Pose(0, 27, 0, arm: arm, leg: feetAt(25)),
    const Limb.to(34, 54),
    const Limb.to(9, 47),
    [
      const Beam(Pt(-12, 17.5), Pt(10, 17.5), width: 4),
      const Beam(Pt(0, 17), Pt(0, 0), width: 3),
      const Beam(Pt(12, 34), Pt(12, 54), width: 5),
      const Beam(Pt(12, 34), Pt(46, 20), width: 2.4),
      const Beam(Pt(46, 0), Pt(46, 98), width: 4),
      const Beam(Pt(44, 96), Pt.on(Joint.hand), width: 2.4),
      bareBar,
    ],
  ),
  'ex_band_row': _pull(
    (arm) => Pose(0, 8, 4, arm: arm, leg: const Limb.to(47, 5), foot: 170),
    const Limb.to(34, 28),
    const Limb.to(8, 22),
    const [
      Beam(
        Pt.on(Joint.foot, 3, 5),
        Pt.on(Joint.hand),
        width: 2,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
    end:
        (arm) => Pose(0, 8, -4, arm: arm, leg: const Limb.to(47, 5), foot: 170),
  ),
  'ex_cable_face_pull': _pull(
    (arm) => Pose(0, 52, 0, arm: arm),
    const Limb.to(34, 88),
    const Limb.at(-3, 85, 9, 94),
    [...tower(62, 98), cableFrom(62, 98)],
    end: (arm) => Pose(0, 52, -5, arm: arm),
  ),
  'ex_band_pull_apart': Demo(
    [
      for (final arm in const [Limb.at(12, 75, 8, 78), Limb.at(26, 82, 43, 82)])
        Pose(0, 52, 0, arm: arm, leg: const Limb.to(8, 3)),
    ],
    gear: const [
      Beam(
        Pt.on(Joint.farHand),
        Pt.on(Joint.hand),
        width: 2,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
    isFront: true,
  ),
  'ex_barbell_rack_pull': const Demo(
    [
      Pose(-13, 44, 45, arm: Limb.to(8, 31)),
      Pose(0, 52, -2, arm: Limb.to(5, 47)),
    ],
    gear: [
      Beam(Pt(-14, 29), Pt(28, 29), width: 2.6),
      Beam(Pt(28, 0), Pt(28, 100), width: 3),
      plate,
    ],
  ),
  'ex_back_extension': _backExtension(const []),
  'ex_weighted_back_extension': _backExtension(const [
    Disc(Pt.on(Joint.chest, 0, 0), 7),
  ]),
  'ex_barbell_good_morning': Demo(
    [
      Pose(0, 52, 0, arm: holdOnBack(0)),
      Pose(-16, 48, 72, arm: holdOnBack(72)),
    ],
    gear: const [Disc(Pt.on(Joint.traps), 9)],
  ),
  'ex_superman': const Demo([
    Pose(
      0,
      8,
      88,
      arm: Limb.aim(88, 90),
      leg: Limb.aim(-88, -88),
      foot: -85,
      head: -15,
    ),
    Pose(
      0,
      8,
      70,
      arm: Limb.aim(108, 112),
      leg: Limb.aim(-108, -110),
      foot: -108,
      head: -15,
    ),
  ]),
  'ex_bird_dog': const Demo([
    Pose(
      0,
      29,
      78,
      arm: Limb.to(30, 3),
      farArm: Limb.to(32, 4),
      leg: Limb.aim(0, -90),
      farLeg: Limb.aim(2, -90),
      foot: -90,
    ),
    Pose(
      0,
      29,
      78,
      arm: Limb.to(30, 3),
      farArm: Limb.aim(98, 100),
      leg: Limb.aim(-92, -94),
      farLeg: Limb.aim(2, -90),
      foot: -60,
      farFoot: -90,
    ),
  ]),
  'ex_machine_reverse_hyperextension': Demo(
    [
      for (final a in [5.0, -90.0])
        Pose(
          0,
          62,
          90,
          arm: const Limb.to(24, 42),
          leg: Limb.aim(a, a),
          foot: a + 60,
        ),
    ],
    gear: const [
      Beam(Pt(0, 51), Pt(44, 51), width: 5),
      Beam(Pt(10, 50), Pt(10, 0), width: 3),
      Beam(Pt(40, 50), Pt(40, 0), width: 3),
      Beam(Pt(20, 42), Pt(28, 42), width: 3),
      Beam(Pt(4, 48), Pt.on(Joint.foot), width: 2.4),
      Disc(Pt.on(Joint.foot, 0, 0), 5, isInFront: false),
    ],
  ),
  for (final (id, gear) in [
    ('ex_barbell_shrug', [barFront]),
    (
      'ex_dumbbell_shrug',
      const [Dumbbell(Pt.on(Joint.hand)), Dumbbell(Pt.on(Joint.farHand))],
    ),
  ])
    id: Demo(
      [
        for (final lift in [0.0, 6.0])
          Pose(
            0,
            52,
            0,
            arm: const Limb.aim(10, 6),
            leg: const Limb.to(8, 3),
            shrug: lift,
          ),
      ],
      gear: gear,
      isFront: true,
    ),
  'ex_barbell_upright_row': Demo(
    [
      for (final y in [48.0, 70.0])
        Pose(0, 52, 0, arm: Limb.to(7, y), leg: const Limb.to(8, 3)),
    ],
    gear: const [BarFront(plate: 8)],
    isFront: true,
  ),
  'ex_plate_neck_curl': Demo(
    [
      for (final h in [-25.0, 40.0])
        Pose(
          0,
          29,
          -90,
          head: h,
          arm: const Limb.at(-38, 36, -44, 44),
          leg: feetAt(24),
        ),
    ],
    gear: const [
      Beam(Pt(12, 19.5), Pt(-32, 19.5), width: 4),
      Beam(Pt(8, 18), Pt(8, 0), width: 2),
      Beam(Pt(-28, 18), Pt(-28, 0), width: 2),
      Beam(
        Pt.on(Joint.head, -9, 7, 0, 10),
        Pt.on(Joint.head, 8, 10, 13, -1),
        width: 3.4,
        tone: Tone.weight,
      ),
    ],
  ),
  'ex_plate_neck_extension': Demo(
    [
      for (final h in [45.0, -25.0])
        Pose(
          0,
          29,
          90,
          head: h,
          arm: const Limb.at(38, 40, 46, 34),
          leg: const Limb.aim(-78, -40),
          foot: 10,
        ),
    ],
    gear: const [
      Beam(Pt(-12, 19.5), Pt(32, 19.5), width: 4),
      Beam(Pt(-8, 18), Pt(-8, 0), width: 2),
      Beam(Pt(28, 18), Pt(28, 0), width: 2),
      Beam(
        Pt.on(Joint.head, -1, 10, -13, 3),
        Pt.on(Joint.head, 12, -2, 2, 12),
        width: 3.4,
        tone: Tone.weight,
      ),
    ],
  ),
  'ex_band_isometric_neck_hold': const Demo(
    [stand],
    gear: [
      Beam(Pt(52, 0), Pt(52, 112), width: 4),
      Beam(
        Pt(52, 95),
        Pt.on(Joint.head, -6, 2),
        width: 2,
        tone: Tone.band,
        isInFront: true,
      ),
    ],
  ),
};
