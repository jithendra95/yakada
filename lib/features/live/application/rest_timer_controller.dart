import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import 'live_events.dart';
import 'live_workout_controller.dart';
import 'workout_notification_controller.dart';

/// The running rest timer, or null.
final restTimerProvider =
    NotifierProvider<RestTimerController, RestTimerState?>(
      RestTimerController.new,
    );

/// Counts down to a stored end time. The scheduled notification makes the
/// sound, in the foreground too, so an alert never plays twice.
class RestTimerController extends Notifier<RestTimerState?> {
  /// An expiry noticed later than this gets no alert. The app was suspended,
  /// so the notification has done the job.
  static const _maxLateness = Duration(seconds: 2);

  Timer? _timer;
  Future<void> _tail = Future.value();
  int _generation = 0;
  Completer<void> _restored = Completer();

  /// False until the stored timer is known.
  bool get isRestored => _restored.isCompleted;
  Future<void> get restored => _restored.future;

  /// Completes when storage and the alert match the latest state.
  Future<void> get settled => _tail;

  @override
  RestTimerState? build() {
    final workoutId = ref.watch(
      activeWorkoutIdProvider.select((id) => id.valueOrNull),
    );
    ref.listen(appLifecycleProvider, (_, next) {
      if (next.isVisible) _rearm();
    });
    // The system holds the alert, so a new sound needs a new alert.
    ref.listen(
      settingsProvider.select((s) => (s.restSound, s.soundLevel, s.vibrate)),
      (_, _) {
        // Near zero, a new alert would cancel the one that is about to ring.
        final timer = state;
        if (timer != null && timer.endsAt.isAfter(_now)) unawaited(_sync());
      },
    );
    final generation = ++_generation;
    final restored = _restored = Completer();
    ref.onDispose(() {
      _generation++;
      _timer?.cancel();
    });
    if (workoutId == null) {
      restored.complete();
    } else {
      unawaited(
        _restore(workoutId, generation).whenComplete(restored.complete),
      );
    }
    return null;
  }

  DateTime get _now => ref.read(clockProvider)();

  Future<void> _restore(String workoutId, int generation) async {
    final RestTimerState? saved;
    try {
      saved = await ref.read(activeWorkoutRepositoryProvider).loadRestTimer();
    } catch (_) {
      return;
    }
    if (generation != _generation || state != null) return;
    if (saved == null || saved.workoutId != workoutId) return;
    state = saved;
    _rearm();
    if (state != null) unawaited(_sync());
  }

  void start({
    required String workoutId,
    required String workoutExerciseId,
    required int seconds,
    String? setId,
  }) {
    if (seconds <= 0) return;
    _set(
      RestTimerState(
        workoutId: workoutId,
        workoutExerciseId: workoutExerciseId,
        setId: setId,
        endsAt: _now.add(Duration(seconds: seconds)),
        totalSeconds: seconds,
      ),
      askPermission: true,
    );
  }

  /// Moves the end by [seconds]. The timer ends if nothing remains.
  void adjust(int seconds) {
    final timer = state;
    if (timer == null) return;
    final endsAt = timer.endsAt.add(Duration(seconds: seconds));
    final left = endsAt.difference(_now).inSeconds;
    if (left <= 0) return skip();
    _set(
      timer.copyWith(
        endsAt: endsAt,
        totalSeconds: max(left, timer.totalSeconds + seconds),
      ),
    );
  }

  void skip() {
    if (state != null) _set(null);
  }

  /// Like [skip], but also clears the alert of an expired timer. Completes when
  /// the alert is cancelled.
  Future<void> stop() {
    _set(null);
    return _tail;
  }

  /// Stops the timer if [setId] started it.
  void cancelForSet(String setId) {
    if (state?.setId == setId) skip();
  }

  void _set(RestTimerState? next, {bool askPermission = false}) {
    state = next;
    _rearm();
    unawaited(_sync(askPermission: askPermission));
  }

  void _rearm() {
    _timer?.cancel();
    final timer = state;
    if (timer == null) return;
    final left = timer.endsAt.difference(_now);
    if (left <= Duration.zero) {
      _expire(timer, late: -left);
    } else {
      _timer = Timer(left, _rearm);
    }
  }

  void _expire(RestTimerState timer, {required Duration late}) {
    state = null;
    unawaited(_sync(keepNotification: true));
    final visible = ref.read(appLifecycleProvider).isVisible;
    if (!visible || late > _maxLateness) return;
    if (ref.read(settingsProvider).vibrate) Haptics.celebrate();
    ref.read(liveEventProvider.notifier).state = RestOverEvent(
      exerciseName: _exerciseName(timer),
    );
  }

  String _exerciseName(RestTimerState timer) =>
      ref
          .read(liveWorkoutProvider)
          .valueOrNull
          ?.exercises[timer.workoutExerciseId]
          ?.exercise
          .name ??
      'your next set';

  /// Saves the timer, then the notification. Calls run one after another and
  /// always use the latest state.
  Future<void> _sync({
    bool askPermission = false,
    bool keepNotification = false,
  }) {
    final generation = _generation;
    return _tail = _tail.then((_) async {
      if (generation != _generation) return;
      final target = state;
      try {
        await ref.read(activeWorkoutRepositoryProvider).saveRestTimer(target);
      } catch (_) {
        // The workout is gone, or storage failed. The countdown still works.
      }
      if (generation != _generation || state != target) return;
      try {
        final notifications = ref.read(notificationServiceProvider);
        if (target == null) {
          if (!keepNotification) await notifications.cancelRest();
          return;
        }
        if (askPermission) {
          await ref.read(askNotificationPermissionProvider)();
          if (generation != _generation || state != target) return;
        }
        final settings = ref.read(settingsProvider);
        await notifications.scheduleRestEnd(
          endsAt: target.endsAt,
          exerciseName: _exerciseName(target),
          sound: settings.restSound,
          level: settings.soundLevel,
          vibrate: settings.vibrate,
        );
      } catch (_) {
        // The in-app timer works without notifications.
      }
    });
  }
}
