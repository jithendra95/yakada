import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/bootstrap.dart';
import 'package:yakada/data/providers.dart';

import '../helpers/fakes.dart';
import '../helpers/test_env.dart';

void main() {
  test('bootstrap installs the bundled exercises and templates', () async {
    final db = openMemoryDatabase();
    addTearDown(db.close);
    final notifications = FakeNotificationService();
    final container = await bootstrap(
      database: db,
      overrides: [
        assetLoaderProvider.overrideWithValue((p) => File(p).readAsString()),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
    );
    addTearDown(container.dispose);
    expect(notifications.initCalls, 1);

    final all =
        await container.read(exerciseRepositoryProvider).watchAll().first;
    expect(all.length, greaterThan(100));
    final seed = container.read(seedServiceProvider);
    final templates =
        await container.read(routineRepositoryProvider).starterTemplates();
    expect(templates, isNotEmpty);
    // No exercise is missing from the library.
    expect(
      [for (final t in templates) t.exercises.length],
      [for (final s in await seed.loadStarters()) s.exercises.length],
    );
  });
}
