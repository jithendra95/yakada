import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../domain/domain.dart';

/// The lifecycle state of the app.
final appLifecycleProvider =
    NotifierProvider<AppLifecycleNotifier, AppLifecycleState>(
      AppLifecycleNotifier.new,
    );

class AppLifecycleNotifier extends Notifier<AppLifecycleState> {
  @override
  AppLifecycleState build() {
    final listener = AppLifecycleListener(onStateChange: (s) => state = s);
    ref.onDispose(listener.dispose);
    return WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
  }
}

extension AppLifecycleX on AppLifecycleState {
  bool get isVisible =>
      this == AppLifecycleState.resumed || this == AppLifecycleState.inactive;
}

/// Something to show in the banner of the live screens.
sealed class LiveEvent {
  const LiveEvent();
}

class RecordEvent extends LiveEvent {
  const RecordEvent({required this.exerciseName, required this.hits});

  final String exerciseName;
  final List<RecordHit> hits;
}

class RestOverEvent extends LiveEvent {
  const RestOverEvent({required this.exerciseName});

  final String exerciseName;
}

/// The latest event. Use `ref.listen`, so old events never show again.
final liveEventProvider = StateProvider<LiveEvent?>((ref) => null);

/// Increases when the user taps the workout notification.
final openLoggerProvider = StateProvider<int>((ref) => 0);

/// True while changes could not be saved.
final liveSaveFailedProvider = StateProvider<bool>((ref) => false);

/// Keeps the screen on. Tests can replace it.
final wakelockProvider = Provider<Future<void> Function(bool on)>(
  (ref) => (on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // The logger works without the wakelock.
    }
  },
);
