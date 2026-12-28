import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:yakada/app/app.dart';
import 'package:yakada/app/bootstrap.dart';
import 'package:yakada/data/db/database.dart';
import 'package:yakada/data/providers.dart';

import '../test/helpers/big_history.dart';
import '../test/helpers/fakes.dart';

/// Measures the app with 1,500 workouts. The name has no `_test` suffix, so a
/// normal integration run skips it. Run it in profile mode:
///
/// flutter drive --profile --driver=test_driver/integration_test.dart \
///   --target=integration_test/performance.dart -d DEVICE
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('large history', (tester) async {
    final folder = await Directory.systemTemp.createTemp('perf');
    final db = AppDatabase(
      NativeDatabase.createInBackground(File(p.join(folder.path, 'db'))),
    );
    final container = await bootstrap(
      database: db,
      overrides: [
        notificationServiceProvider.overrideWithValue(
          FakeNotificationService(),
        ),
      ],
    );
    await insertBigHistory(db, newest: DateTime.now());

    final report = <String, dynamic>{};
    Future<void> measure(String name, Future<void> Function() action) async {
      final frames = <FrameTiming>[];
      void collect(List<FrameTiming> batch) => frames.addAll(batch);
      SchedulerBinding.instance.addTimingsCallback(collect);
      final watch = Stopwatch()..start();
      await action();
      final elapsed = watch.elapsedMilliseconds;
      // The engine reports timings in batches, up to one second late.
      await tester.pump(const Duration(milliseconds: 1200));
      SchedulerBinding.instance.removeTimingsCallback(collect);
      List<double> sorted(Duration Function(FrameTiming) of) =>
          [for (final f in frames) of(f).inMicroseconds / 1000]..sort();
      final build = sorted((f) => f.buildDuration);
      final raster = sorted((f) => f.rasterDuration);
      double at(List<double> l, double q) =>
          l.isEmpty ? 0 : l[((l.length - 1) * q).round()];
      report[name] = {
        'elapsed_ms': elapsed,
        'frames': frames.length,
        'build_ms_p50_p90_p99_max': [
          for (final q in [0.5, 0.9, 0.99, 1.0]) at(build, q),
        ],
        'raster_ms_p50_p90_p99_max': [
          for (final q in [0.5, 0.9, 0.99, 1.0]) at(raster, q),
        ],
      };
    }

    // The longest gap between timer ticks shows how long the UI freezes.
    Future<void> toggleWarmups(bool value) async {
      final watch = Stopwatch()..start();
      var last = 0, longest = 0, done = false;
      final work = container
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(includeWarmups: value))
          .whenComplete(() => done = true);
      while (!done) {
        await Future<void>.delayed(const Duration(milliseconds: 4));
        final now = watch.elapsedMilliseconds;
        if (now - last > longest) longest = now - last;
        last = now;
      }
      await work;
      report['toggle_warmups_$value'] = {
        'elapsed_ms': watch.elapsedMilliseconds,
        'longest_freeze_ms': longest,
      };
    }

    await toggleWarmups(true);
    await toggleWarmups(false);

    await measure('open_home', () async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const YakadaApp(),
        ),
      );
      await tester.pumpAndSettle();
    });
    final list = find.byType(Scrollable).first;
    await measure('scroll_history', () async {
      for (var i = 0; i < 8; i++) {
        await tester.fling(list, const Offset(0, -900), 5000);
        await tester.pumpAndSettle();
      }
    });
    await measure('open_statistics', () async {
      await tester.fling(list, const Offset(0, 900), 9000);
      await tester.tap(find.byTooltip('Statistics').first);
      await tester.pumpAndSettle();
    });

    binding.reportData = report;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    await db.close();
    await folder.delete(recursive: true);
  });
}
