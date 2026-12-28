import 'dart:typed_data';
import 'dart:ui';

import '../../domain/models/enums.dart';

/// Hand-drawn figure outlines. One unit is 1/200 of the body height. Each list
/// holds points of the right half; x = 0 is the body's centre line.
abstract final class BodyShapes {
  /// Half the width of one figure.
  static const halfWidth = 48.0;
  static const height = 200.0;

  /// One path for the whole body, so overlapping parts leave no seams.
  static final Path silhouette = [
    _smooth(_outline),
    _smooth(_outline).transform(_mirror),
    _both([_smooth(_hand)]),
    _both([_smooth(_foot)]),
    _head,
  ].reduce((a, b) => Path.combine(PathOperation.union, a, b));

  static final Map<Muscle, Path> front = _build(_front);
  static final Map<Muscle, Path> back = _build(_back);

  static final _mirror = Float64List.fromList([
    ...[-1, 0, 0, 0],
    ...[0, 1, 0, 0],
    ...[0, 0, 1, 0],
    ...[0, 0, 0, 1],
  ]);

  static final Path _head = _smooth(const [
    (0, 1),
    (5.5, 2.6),
    (8.2, 8),
    (7.8, 14.5),
    (5, 20.6),
    (2, 23.6),
    (-2, 23.6),
    (-5, 20.6),
    (-7.8, 14.5),
    (-8.2, 8),
    (-5.5, 2.6),
  ]);

  static const _outline = [
    (-1.0, 20.0),
    (5.6, 20.0),
    (6.0, 28.0),
    (12.0, 33.0),
    (22.0, 36.2),
    (28.6, 41.5),
    (30.8, 51.0),
    (33.6, 61.0),
    (36.4, 72.0),
    (40.4, 84.0),
    (43.0, 98.0),
    (39.0, 99.5),
    (33.6, 88.0),
    (28.4, 75.0),
    (25.0, 66.0),
    (22.2, 57.5),
    (20.6, 66.0),
    (17.0, 77.0),
    (17.6, 87.0),
    (21.0, 97.0),
    (22.0, 111.0),
    (20.4, 127.0),
    (16.8, 142.0),
    (18.6, 155.0),
    (17.0, 169.0),
    (13.4, 184.0),
    (13.2, 191.0),
    (7.6, 191.0),
    (7.4, 183.0),
    (5.2, 167.0),
    (5.0, 153.0),
    (5.8, 142.0),
    (3.6, 126.0),
    (1.6, 114.0),
    (-1.0, 109.0),
  ];

  static const _hand = [
    (38.6, 97.0),
    (43.2, 96.0),
    (46.6, 102.0),
    (47.0, 110.0),
    (44.6, 115.5),
    (41.6, 114.0),
    (39.4, 105.0),
  ];

  static const _foot = [
    (7.4, 187.0),
    (13.2, 187.0),
    (16.0, 194.0),
    (17.6, 198.0),
    (12.0, 199.6),
    (7.4, 198.6),
    (6.6, 193.0),
  ];

  static const _forearm = [
    (29.6, 74.0),
    (32.0, 72.6),
    (35.6, 74.0),
    (39.2, 84.0),
    (41.4, 95.6),
    (39.2, 96.6),
    (34.6, 87.4),
    (30.6, 79.0),
  ];

  static const _front = <Muscle, List<List<(double, double)>>>{
    Muscle.neck: [
      [(0.7, 25), (4.8, 25.4), (5.0, 30), (2.8, 35.4), (0.7, 36)],
    ],
    Muscle.traps: [
      [(6.2, 29.6), (12, 34), (18.4, 36.4), (12, 37.6), (4.6, 36.6)],
    ],
    Muscle.shoulders: [
      [
        (18.6, 38.2),
        (23.4, 38.2),
        (28.0, 42.6),
        (29.6, 50.6),
        (28.4, 54.0),
        (24.6, 50.6),
        (21.2, 44.6),
      ],
    ],
    Muscle.chest: [
      [
        (0.8, 40),
        (7, 38.8),
        (16.4, 39.4),
        (20.4, 45),
        (22, 51),
        (18.4, 56),
        (10, 58.4),
        (3, 57),
        (0.8, 54),
      ],
    ],
    Muscle.biceps: [
      [
        (23.4, 53),
        (26.6, 54),
        (30, 56.4),
        (32.6, 64),
        (33.4, 71),
        (29.6, 71.6),
        (25.8, 64.4),
      ],
    ],
    Muscle.forearms: [_forearm],
    Muscle.abdominals: [
      [(0.8, 60), (4, 59.6), (8, 60.4), (8.4, 66), (4, 67), (0.8, 66.6)],
      [(0.8, 68.4), (4, 68.8), (8.4, 68), (8.4, 74.4), (4, 75), (0.8, 74.8)],
      [(0.8, 76.6), (4, 76.8), (8.4, 76.4), (8.6, 83.6), (4, 84.4), (0.8, 84)],
      [(0.8, 86), (4, 86.2), (8.8, 85.6), (8, 93), (4.4, 99), (0.8, 101)],
      [
        (10, 60.6),
        (14.6, 59.8),
        (20, 57.6),
        (19, 66),
        (15.6, 76.4),
        (16, 86),
        (10.6, 92),
        (10.2, 78),
      ],
    ],
    Muscle.abductors: [
      [(16.6, 89), (19.4, 96), (20.8, 106), (18.6, 103), (14.6, 95)],
    ],
    Muscle.adductors: [
      [(1.6, 104), (4, 102), (7.4, 108), (7.4, 118), (5, 126), (3, 115)],
    ],
    Muscle.quadriceps: [
      [
        (12.6, 97),
        (16.6, 104),
        (17, 117),
        (14.8, 130),
        (12, 135),
        (9.4, 129),
        (8.6, 116),
        (8.2, 104),
      ],
      [
        (18.8, 107),
        (21, 112),
        (19.6, 126),
        (16.4, 138.4),
        (14.8, 135),
        (18, 121),
      ],
      [(6.8, 124), (9, 131), (11, 137.6), (8.6, 141), (6, 138), (5.2, 130)],
    ],
    Muscle.calves: [
      [(14, 147), (17, 151), (17.4, 159), (15.2, 170), (12.8, 180), (13, 163)],
      [(6.6, 149), (9.4, 153), (10.4, 166), (9.6, 180), (7.4, 173), (5.8, 160)],
    ],
  };

  static const _back = <Muscle, List<List<(double, double)>>>{
    Muscle.neck: [
      [(0.7, 22.4), (4.6, 22.4), (4.8, 28), (3, 30), (0.7, 30.6)],
    ],
    Muscle.traps: [
      [
        (0.7, 32.4),
        (5.4, 30),
        (11, 34),
        (19, 37),
        (14, 40),
        (8.4, 44.6),
        (5, 54),
        (0.7, 65),
      ],
    ],
    Muscle.shoulders: [
      [
        (17.4, 39.6),
        (23.4, 38.6),
        (28.2, 43),
        (29.8, 51.6),
        (27, 53),
        (22.6, 48),
      ],
    ],
    Muscle.upperBack: [
      [
        (15, 41.6),
        (19, 45.6),
        (23.4, 51.6),
        (21.6, 56.4),
        (14, 54.8),
        (6.8, 55.4),
        (9.4, 46.4),
      ],
    ],
    Muscle.lats: [
      [
        (6.2, 57.4),
        (13.6, 56.8),
        (21, 58.8),
        (19.6, 67.4),
        (15.8, 76.8),
        (10, 81.4),
        (5.8, 74.6),
        (3.2, 66),
      ],
    ],
    Muscle.lowerBack: [
      [(0.7, 68), (2.4, 69), (8.8, 82.6), (10, 88.4), (5, 91), (0.7, 93)],
    ],
    Muscle.triceps: [
      [
        (24, 54),
        (28.8, 55),
        (32, 61),
        (34.2, 70.6),
        (31, 72),
        (27, 67.4),
        (24.2, 60),
      ],
    ],
    Muscle.forearms: [_forearm],
    Muscle.abductors: [
      [(12, 83.6), (16, 80), (17, 87), (19.6, 94), (16.4, 92), (11.4, 88.6)],
    ],
    Muscle.glutes: [
      [
        (0.8, 95.4),
        (6, 92.6),
        (12.4, 91.6),
        (18.6, 95.6),
        (20.8, 104),
        (17, 111),
        (8, 113),
        (1.4, 109.6),
      ],
    ],
    Muscle.adductors: [
      [(2, 113), (4.6, 114.6), (5.4, 125), (5, 132), (3.6, 122)],
    ],
    Muscle.hamstrings: [
      [
        (13.6, 114.4),
        (20.6, 110.4),
        (19.6, 125),
        (16, 141),
        (13.6, 136),
        (12.8, 124),
      ],
      [
        (6.2, 114.8),
        (11.8, 114.6),
        (11.4, 126),
        (10.6, 138),
        (7, 143),
        (6.2, 129),
      ],
    ],
    Muscle.calves: [
      [(12.6, 148), (16.6, 149.6), (17.8, 157), (16, 167), (12.6, 169)],
      [(6.4, 150), (11, 148), (11.2, 169), (8, 169.6), (5.8, 160)],
      [(8.2, 172.4), (11.8, 171.8), (15.2, 170.6), (13, 182), (8.6, 183)],
    ],
  };

  static Map<Muscle, Path> _build(
    Map<Muscle, List<List<(double, double)>>> shapes,
  ) => shapes.map(
    (muscle, parts) =>
        MapEntry(muscle, _both([for (final part in parts) _smooth(part)])),
  );

  /// Adds the mirror image of the right half.
  static Path _both(List<Path> right) {
    final path = Path();
    for (final part in right) {
      path
        ..addPath(part, Offset.zero)
        ..addPath(part, Offset.zero, matrix4: _mirror);
    }
    return path;
  }

  /// A closed curve through all [points].
  static Path _smooth(List<(double, double)> points) {
    Offset at(int i) {
      final (x, y) = points[i % points.length];
      return Offset(x, y);
    }

    // A sixth of the neighbour distance is a Catmull-Rom spline. A smaller
    // share keeps some of the corners.
    const pull = 0.14;
    final n = points.length;
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 0; i < n; i++) {
      final a = at(i);
      final b = at(i + 1);
      final c1 = a + (b - at(i + n - 1)) * pull;
      final c2 = b - (at(i + 2) - a) * pull;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.dx, b.dy);
    }
    return path..close();
  }
}
