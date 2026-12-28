import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database.dart';
import '../data/providers.dart';
import '../data/repositories/drift_settings_repository.dart';
import '../features/live/application/live_events.dart';
import '../features/live/application/workout_notification_controller.dart';
import '../services/notifications/workout_notification_service.dart';

/// Handles taps on the workout notification while the app is closed.
/// `LiveNotificationActions.kt` starts it by name in its own Flutter engine.
///
/// It uses the controllers of the logger, so both apply the same rules. The app
/// waits in `attach` until this isolate has closed the database.
@pragma('vm:entry-point')
Future<void> workoutActionsMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final service = AndroidWorkoutNotificationService();
  final db = AppDatabase.open();
  ProviderContainer? container;
  try {
    final settings = await DriftSettingsRepository(db).load();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        settingsProvider.overrideWith(() => SettingsNotifier(settings)),
        workoutNotificationServiceProvider.overrideWithValue(service),
        appLifecycleProvider.overrideWith(_NoLifecycle.new),
      ],
    );
    await service.drain(container.read(workoutNotificationProvider).handle);
  } catch (error) {
    debugPrint('Workout actions failed: $error');
  } finally {
    container?.dispose();
    await db.close();
    await service.finishBackground();
  }
}

/// No screen exists here, so nothing may vibrate or ask for a permission.
class _NoLifecycle extends AppLifecycleNotifier {
  @override
  AppLifecycleState build() => AppLifecycleState.detached;
}
