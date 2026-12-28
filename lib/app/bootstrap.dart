import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database.dart';
import '../data/providers.dart';
import '../data/repositories/drift_settings_repository.dart';
import '../features/live/application/live_events.dart';
import '../features/live/application/workout_notification_controller.dart';
import '../services/notifications/workout_notification_service.dart';

/// Opens and seeds the database, loads the settings, and prepares
/// notifications. Integration tests pass their own [database]. They get no
/// workout notification, because its buttons act on the app database.
Future<ProviderContainer> bootstrap({
  AppDatabase? database,
  List<Override> overrides = const [],
}) async {
  final workoutNotifications =
      database == null
          ? platformWorkoutNotifications()
          : const NoWorkoutNotificationService();
  final started = Completer<ProviderContainer>();
  started.future.ignore();
  // Comes before the database opens: a background handler may still write.
  await workoutNotifications.attach(
    onAction: (action) async {
      final container = await started.future;
      await container.read(workoutNotificationProvider).handle(action);
    },
    onOpen: () async {
      final container = await started.future;
      container.read(openLoggerProvider.notifier).state++;
    },
  );
  try {
    final container = await _createContainer(
      database ?? AppDatabase.open(),
      workoutNotifications,
      overrides,
    );
    started.complete(container);
    container.read(workoutNotificationProvider);
    return container;
  } catch (error, stack) {
    started.completeError(error, stack);
    rethrow;
  }
}

Future<ProviderContainer> _createContainer(
  AppDatabase db,
  WorkoutNotificationService workoutNotifications,
  List<Override> overrides,
) async {
  final settings = await DriftSettingsRepository(db).load();
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      settingsProvider.overrideWith(() => SettingsNotifier(settings)),
      workoutNotificationServiceProvider.overrideWithValue(
        workoutNotifications,
      ),
      ...overrides,
    ],
  );
  await container.read(seedServiceProvider).ensureSeeded();
  try {
    await container.read(notificationServiceProvider).init();
  } catch (error, stack) {
    // The in-app timer works without notifications, so the app still starts.
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack, library: 'startup'),
    );
  }
  return container;
}
