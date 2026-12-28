import 'dart:math' as math;

import 'figure.dart';

/// Shared positions and gear for the demo files.

double sinOf(double degrees) => math.sin(degrees * math.pi / 180);
double cosOf(double degrees) => math.cos(degrees * math.pi / 180);

const plate = Disc(Pt.on(Joint.hand), 10);
const smallPlate = Disc(Pt.on(Joint.hand), 6.5);
const bareBar = Disc(Pt.on(Joint.hand), 2, isRing: false);
const dumbbell = Dumbbell(Pt.on(Joint.hand));
const farDumbbell = Dumbbell(Pt.on(Joint.farHand), isInFront: false);

/// Dumbbells that point the way the user faces.
const dumbbellAlong = Dumbbell(Pt.on(Joint.hand), angle: 0);
const farDumbbellAlong = Dumbbell(
  Pt.on(Joint.farHand),
  angle: 0,
  isInFront: false,
);
const barFront = BarFront();

const straightArms = Limb.aim(2, 8);

/// Arms that keep their place on a torso that leans at [t] degrees.
Limb crossedArms(double t) => Limb.aim(22 - t, 170 - t);
Limb handsAtHead(double t) => Limb.aim(125 - t, 268 - t);
Limb holdOnBack(double t) => Limb.aim(-25 - t, 178 - t);
Limb holdOnFront(double t) => Limb.aim(50 - t, 202 - t);
Limb armsAlong(double t) => Limb.aim(8 - t, 16 - t);

/// Hands together in front of the chest.
const goblet = Limb.aim(10, 150);
const onHip = Limb.aim(40, -50);

const stand = Pose(0, 52, 0);
const standFront = Pose(0, 52, 0, leg: Limb.to(8, 3));

/// A cable from a pulley to the near hand.
Gear cableFrom(double x, double y, [Joint to = Joint.hand]) =>
    Beam(Pt(x, y), Pt.on(to), width: 1.2, tone: Tone.cable, isInFront: true);

/// A tower with a pulley at [y].
List<Gear> tower(double x, double y) => [
  Beam(Pt(x + 5, 0), Pt(x + 5, 118), width: 5),
  Disc(Pt(x, y), 3, tone: Tone.frame, isInFront: false),
];

/// Legs of someone who sits or lies with both feet on the floor.
Limb feetAt(double x) => Limb.to(x, 3);

/// A body in one line from the ankle to the head, at [torso] degrees.
Pose line(
  double ankleX,
  double ankleY,
  double torso, {
  required Limb arm,
  Limb? farArm,
  Limb? farLeg,
  double foot = 90,
  double head = 0,
  double hand = 0,
}) {
  const leg = Bones.thigh + Bones.shin;
  return Pose(
    ankleX + leg * sinOf(torso),
    ankleY + leg * cosOf(torso),
    torso,
    arm: arm,
    farArm: farArm,
    farLeg: farLeg,
    leg: Limb.aim(-torso, -torso),
    foot: foot,
    head: head,
    hand: hand,
  );
}

/// A body that hangs from, or leans on, shoulders at a known point.
Pose fromShoulder(
  double x,
  double y,
  double torso, {
  required Limb arm,
  Limb? farArm,
  Limb leg = const Limb.aim(0, 0),
  Limb? farLeg,
  double foot = 60,
  double head = 0,
}) => Pose(
  x - Bones.torso * sinOf(torso),
  y - Bones.torso * cosOf(torso),
  torso,
  arm: arm,
  farArm: farArm,
  leg: leg,
  farLeg: farLeg,
  foot: foot,
  head: head,
);

/// A bench under a body at [hipX], [hipY] that leans at [torso] degrees.
List<Gear> bench(double hipX, double hipY, double torso, {double seat = 10}) {
  final ux = sinOf(torso), uy = cosOf(torso);
  final fx = uy, fy = -ux;
  double x(double along) => hipX - fx * 9.5 + ux * along;
  double y(double along) => hipY - fy * 9.5 + uy * along;
  final isFlat = torso <= -80;
  return [
    if (!isFlat)
      Beam(Pt(hipX - 5, hipY - 9.5), Pt(hipX + seat, hipY - 9.5), width: 4),
    Beam(
      Pt(x(isFlat ? -10 : 2), y(isFlat ? -10 : 2)),
      Pt(x(torso > -20 ? 30 : 42), y(torso > -20 ? 30 : 42)),
      width: 4,
    ),
    Beam(
      Pt(x(isFlat ? -6 : -1), y(isFlat ? -6 : 0)),
      Pt(x(isFlat ? -6 : -1), 0),
      width: 2,
    ),
    if (y(36) > 6 && torso < -20)
      Beam(Pt(x(34), y(34)), Pt(x(34), 0), width: 2),
  ];
}
