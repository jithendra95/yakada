import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../services/notifications/workout_notification_service.dart';
import '../../../shared/format/formatters.dart';
import 'live_events.dart';
import 'live_state.dart';
import 'live_workout_controller.dart';
import 'rest_timer_controller.dart';

/// Keeps the notification of the active workout up to date. `bootstrap` starts
/// it, and so does the background isolate that handles a button tap.
final workoutNotificationProvider = Provider<WorkoutNotificationController>((
  ref,
) {
  final controller = WorkoutNotificationController(ref);
  ref.onDispose(controller._dispose);
  return controller;
});

/// Asks for the notification permission at most once per app run. Returns null
/// if the app asked before or cannot ask now.
final askNotificationPermissionProvider = Provider<Future<bool?> Function()>((
  ref,
) {
  var asked = false;
  return () async {
    // The system dialog needs a visible activity.
    if (asked || !ref.read(appLifecycleProvider).isVisible) return null;
    asked = true;
    return ref.read(notificationServiceProvider).requestPermission();
  };
});

/// Identifies a rest. The end and the total move together, so ±15 s keeps it.
String restKeyOf(RestTimerState rest) =>
    '${rest.endsAt.millisecondsSinceEpoch - rest.totalSeconds * 1000}';

WorkoutNotification buildWorkoutNotification(
  LiveState live,
  RestTimerState? rest,
  Formatters format,
) {
  final next = nextOpenSet(live.items);
  var line = live.items.isEmpty ? 'No exercises yet' : 'All sets are done';
  String? last;
  String? completable;
  if (next != null) {
    final type = next.exercise.exercise.type;
    final values = live.effectiveValues(next.set.id);
    line = 'Next: ${setPositionLabel(next.exercise.sets, next.set.id)}';
    if (firstInvalidField(type, values) == null) {
      line += ', ${format.setLine(type, values)}';
      completable = next.set.id;
    }
    final previous = live.previousOf(next.set.id);
    if (previous != null && firstInvalidField(type, previous) == null) {
      last = 'Last time: ${format.setLine(type, previous)}';
    }
  }
  final clock = live.workout.clock;
  return WorkoutNotification(
    workout: live.workout.title,
    title: next?.exercise.exercise.name ?? live.workout.title,
    text: clock.isRunning ? line : 'Paused. $line',
    last: last,
    startedAt: clock.runningSince?.subtract(
      Duration(seconds: clock.accumulatedS),
    ),
    nextSetId: completable,
    rest: rest == null ? null : (key: restKeyOf(rest), endsAt: rest.endsAt),
  );
}

class WorkoutNotificationController {
  WorkoutNotificationController(this._ref) {
    if (!_service.isSupported) return;
    _ref.listen(liveWorkoutProvider, (_, _) => _schedule());
    _ref.listen(restTimerProvider, (_, _) => _schedule());
    _ref.listen(formattersProvider, (_, _) => _schedule());
    _ref.listen(
      settingsProvider.select((s) => s.workoutNotification),
      (_, _) => _schedule(),
    );
    _schedule();
  }

  /// Android drops updates above a few per second, so typing waits this long.
  static const typingDelay = Duration(milliseconds: 400);

  final Ref _ref;
  WorkoutNotification? _shown;
  bool _isKnown = false;
  bool _isDisposed = false;
  Timer? _timer;
  Future<void> _tail = Future.value();

  WorkoutNotificationService get _service =>
      _ref.read(workoutNotificationServiceProvider);

  void _dispose() {
    _isDisposed = true;
    _timer?.cancel();
  }

  void _schedule() {
    final next = _content();
    if (next == null) return;
    final (content,) = next;
    if (_isKnown && content == _shown) {
      // A change was taken back before it was sent.
      _timer?.cancel();
      _timer = null;
      return;
    }
    final isTextOnly =
        content != null &&
        _shown != null &&
        content.rest?.endsAt == _shown!.rest?.endsAt &&
        content.nextSetId == _shown!.nextSetId;
    if (isTextOnly) {
      _timer ??= Timer(typingDelay, flush);
    } else {
      unawaited(flush());
    }
  }

  /// The wanted notification in a record. Null while the state still loads.
  (WorkoutNotification?,)? _content() {
    if (_isDisposed) return null;
    final live = _ref.read(liveWorkoutProvider);
    if (!live.hasValue) return null;
    final state = live.value;
    if (state == null || !_ref.read(settingsProvider).workoutNotification) {
      return (null,);
    }
    final rest = _ref.read(restTimerProvider.notifier);
    if (!rest.isRestored) {
      // Without this, a relaunch would replace a running countdown.
      unawaited(rest.restored.then((_) => _schedule()));
      return null;
    }
    return (
      buildWorkoutNotification(
        state,
        _ref.read(restTimerProvider),
        _ref.read(formattersProvider),
      ),
    );
  }

  /// Sends the latest content now. Calls run one after another.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    return _tail = _tail.then((_) async {
      final next = _content();
      if (next == null) return;
      final (content,) = next;
      if (_isKnown && content == _shown) return;
      _isKnown = true;
      _shown = content;
      if (content == null) return _service.cancel();
      await _service.show(content);
      unawaited(_askPermission());
    });
  }

  Future<void> _askPermission() async {
    final isAllowed = await _ref.read(askNotificationPermissionProvider)();
    // The system ignored the notification that came before the permission.
    if (isAllowed != true || _isDisposed) return;
    _isKnown = false;
    await flush();
  }

  /// Runs a button tap through the same controllers as the logger. Completes
  /// when storage, the rest alert, and the notification agree.
  Future<void> handle(WorkoutAction action) async {
    await _ref.read(liveWorkoutProvider.future);
    final live = _ref.read(liveWorkoutProvider.notifier);
    final rest = _ref.read(restTimerProvider.notifier);
    await rest.restored;
    final running = _ref.read(restTimerProvider);
    final key = running == null ? null : restKeyOf(running);
    switch (action) {
      case CompleteSetAction(:final setId):
        live.completeSet(setId);
      case AdjustRestAction(:final restKey, :final seconds):
        if (restKey == key) rest.adjust(seconds);
      case SkipRestAction(:final restKey):
        if (restKey == key) rest.skip();
    }
    await live.flush();
    await rest.settled;
    await flush();
  }
}
