import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/body_map/body_map.dart';
import 'package:yakada/shared/body_map/body_shapes.dart';
import 'package:yakada/shared/theme/app_theme.dart';
import 'package:yakada/shared/theme/app_tokens.dart';

void main() {
  test('every body muscle has a shape inside the silhouette', () {
    const notDrawn = {Muscle.cardio, Muscle.fullBody, Muscle.other};
    final drawn = {...BodyShapes.front.keys, ...BodyShapes.back.keys};
    expect(drawn, Muscle.values.toSet().difference(notDrawn));

    final body = BodyShapes.silhouette;
    for (final view in [BodyShapes.front, BodyShapes.back]) {
      for (final MapEntry(key: muscle, value: path) in view.entries) {
        final outside = Path.combine(PathOperation.difference, path, body);
        // The glutes hang a little below the gap between the legs.
        final spill = outside.getBounds();
        expect(
          spill.isEmpty || spill.shortestSide < 3.5,
          isTrue,
          reason: '${muscle.name} leaves the body: $spill',
        );
      }
    }
    expect(body.getBounds().right, lessThanOrEqualTo(BodyShapes.halfWidth));
    expect(body.getBounds().bottom, lessThanOrEqualTo(BodyShapes.height));
  });

  test('scale gives the most trained muscle 1 and skips undrawn ones', () {
    expect(
      BodyMap.scale({Muscle.chest: 8, Muscle.triceps: 4, Muscle.cardio: 20}),
      {Muscle.chest: 1, Muscle.triceps: 0.5},
    );
    expect(BodyMap.scale({Muscle.cardio: 3, Muscle.chest: 0}), isEmpty);
  });

  test('shade grows with intensity and stays neutral at zero', () {
    for (final tokens in [AppTokens.dark, AppTokens.light]) {
      double distance(double intensity) {
        final a = BodyMap.shade(tokens, intensity);
        return (a.r - tokens.accent.r).abs() +
            (a.g - tokens.accent.g).abs() +
            (a.b - tokens.accent.b).abs();
      }

      expect(distance(0), greaterThan(distance(0.01)));
      expect(distance(0.3), greaterThan(distance(0.8)));
      expect(BodyMap.shade(tokens, 1), tokens.accent);
      expect(BodyMap.shade(tokens, 5), tokens.accent);
    }
  });

  testWidgets('screen readers hear the trained muscles in order', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const BodyMap(
          intensity: {Muscle.biceps: 0.2, Muscle.lats: 1, Muscle.neck: 0},
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('Body map. Most trained first: Lats, Biceps.'),
      findsOneWidget,
    );
  });
}
