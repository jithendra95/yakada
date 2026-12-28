import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/shared/demo/demo_catalog.dart';
import 'package:yakada/shared/demo/figure_painter.dart';
import 'package:yakada/shared/theme/app_tokens.dart';

/// Draws every position of every demo on contact sheets, to check them by eye:
///
///     OUT=/tmp/demos flutter test tool/demo_sheet_test.dart
///
/// `ONLY=squat,row` limits the demos. `THEME=light` uses the light colours.
/// `MID=1` draws the figure halfway to the next position instead.
void main() {
  const cell = 200.0;
  const columns = 8;
  const rows = 5;
  final env = Platform.environment;

  testWidgets('contact sheets', (tester) async {
    final out = Directory(env['OUT'] ?? 'build/demo_sheets')
      ..createSync(recursive: true);
    final data =
        jsonDecode(File('assets/data/exercises.json').readAsStringSync())
            as Map<String, Object?>;
    final muscles = {
      for (final e
          in (data['exercises'] as List<Object?>).cast<Map<String, Object?>>())
        e['id'] as String: Muscle.values.byName(e['primary'] as String),
    };
    final only = (env['ONLY'] ?? '').split(',').where((s) => s.isNotEmpty);
    final cells = [
      for (final MapEntry(key: id, value: demo) in demoCatalog.entries)
        if (only.isEmpty || only.any(id.contains))
          for (var pose = 0; pose < demo.poses.length; pose++) (id, demo, pose),
    ];
    final tokens = env['THEME'] == 'light' ? AppTokens.light : AppTokens.dark;

    await tester.runAsync(() async {
      final sdk = env['FLUTTER_ROOT'];
      final font = File(
        '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      await (FontLoader(
        'Roboto',
      )..addFont(font.readAsBytes().then((b) => b.buffer.asByteData()))).load();

      const perPage = columns * rows;
      for (var page = 0; page * perPage < cells.length; page++) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..drawColor(tokens.raised, BlendMode.src);
        for (final (i, (id, demo, pose))
            in cells.skip(page * perPage).take(perPage).indexed) {
          canvas
            ..save()
            ..translate(i % columns * cell, i ~/ columns * cell);
          FigurePainter(
            demo: demo,
            bounds: demoBounds(demo),
            muscle: muscles[id]!,
            colors: FigureColors.of(tokens, tokens.raised),
            skeleton:
                () => demo.between(
                  pose,
                  (pose + 1) % demo.poses.length,
                  env['MID'] == null ? 0 : 0.5,
                ),
          ).paint(canvas, const Size(cell, cell - 16));
          (TextPainter(
            text: TextSpan(
              text: '${id.substring(3)} $pose',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 11,
                color: tokens.text,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout()).paint(canvas, const Offset(4, cell - 15));
          canvas.restore();
        }
        final image = await recorder.endRecording().toImage(
          (columns * cell).toInt(),
          (rows * cell).toInt(),
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${out.path}/sheet_$page.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    });
  });
}
