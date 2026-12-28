import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/demo/demo_catalog.dart';
import 'package:yakada/shared/demo/figure_painter.dart';
import 'package:yakada/shared/theme/app_tokens.dart';

void main() {
  final data =
      jsonDecode(File('assets/data/exercises.json').readAsStringSync()) as Map;
  final muscles = {
    for (final e in (data['exercises'] as List).cast<Map<String, dynamic>>())
      e['id'] as String: Muscle.values.byName(e['primary'] as String),
  };

  test('covers every built-in exercise except the known gaps', () {
    expect(demoCatalog.keys.toSet().difference(muscles.keys.toSet()), isEmpty);
    // The press goes towards the viewer, so no flat view shows it.
    expect(muscles.keys.toSet().difference(demoCatalog.keys.toSet()), {
      'ex_cable_pallof_press',
    });
  });

  test('every demo paints inside its bounds at every step', () {
    final colors = FigureColors.of(AppTokens.dark, AppTokens.dark.raised);
    for (final MapEntry(key: id, value: demo) in demoCatalog.entries) {
      final bounds = demoBounds(demo);
      expect(bounds.isFinite && !bounds.isEmpty, isTrue, reason: id);
      for (var from = 0; from < demo.poses.length; from++) {
        final to = (from + 1) % demo.poses.length;
        for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
          final skeleton = demo.between(from, to, t);
          for (final p in [
            skeleton.hip,
            skeleton.arm.end,
            skeleton.arm.joint,
            skeleton.farArm.end,
            skeleton.leg.end,
            skeleton.leg.joint,
            skeleton.farLeg.joint,
            skeleton.farLeg.end,
          ]) {
            expect(p.isFinite, isTrue, reason: '$id $from $t');
            expect(
              bounds.inflate(12).contains(p),
              isTrue,
              reason: '$id $from $t: $p is outside $bounds',
            );
            // A loop that is not a cycle never goes from the last to the first.
            if (demo.floor && (demo.isCycle || to > 0)) {
              expect(p.dy, greaterThan(0), reason: '$id $from $t: $p');
            }
          }
          final recorder = ui.PictureRecorder();
          FigurePainter(
            demo: demo,
            bounds: bounds,
            muscle: muscles[id]!,
            colors: colors,
            skeleton: () => skeleton,
          ).paint(Canvas(recorder), const Size(320, 240));
          recorder.endRecording().dispose();
        }
      }
    }
  });
}
