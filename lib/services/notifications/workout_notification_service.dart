import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The notification of the active workout. It holds finished texts, so the
/// platform side can draw it again without Dart, for example when a rest ends.
class WorkoutNotification {
  const WorkoutNotification({
    required this.workout,
    required this.title,
    required this.text,
    this.last,
    this.startedAt,
    this.nextSetId,
    this.rest,
  });

  /// Title of the workout, for the header.
  final String workout;

  /// The exercise of the next set.
  final String title;

  /// The next set and its values.
  final String text;

  /// What you did last time. Only the expanded notification shows it.
  final String? last;

  /// Anchors the elapsed time. Null while the workout is paused.
  final DateTime? startedAt;

  /// The set that the button completes.
  final String? nextSetId;
  final RestPhase? rest;

  Map<String, Object?> toJson() => {
    'workout': workout,
    'title': title,
    'text': text,
    'last': last,
    'startedAt': startedAt?.millisecondsSinceEpoch,
    'nextSetId': nextSetId,
    if (rest case final rest?)
      'rest': {'key': rest.key, 'endsAt': rest.endsAt.millisecondsSinceEpoch},
  };

  @override
  bool operator ==(Object other) =>
      other is WorkoutNotification &&
      other.workout == workout &&
      other.title == title &&
      other.text == text &&
      other.last == last &&
      other.startedAt == startedAt &&
      other.nextSetId == nextSetId &&
      other.rest == rest;

  @override
  int get hashCode =>
      Object.hash(workout, title, text, last, startedAt, nextSetId, rest);

  @override
  String toString() => jsonEncode(toJson());
}

/// A running rest. `key` stays the same when the end moves.
typedef RestPhase = ({String key, DateTime endsAt});

/// A tap on a notification button. The IDs say what the user saw, so a late or
/// repeated tap never acts on something else.
sealed class WorkoutAction {
  const WorkoutAction();

  static WorkoutAction? fromMap(Map<Object?, Object?> map) => switch (map) {
    {'type': 'complete', 'id': final String id} => CompleteSetAction(id),
    {'type': 'adjust', 'id': final String id, 'seconds': final int seconds} =>
      AdjustRestAction(id, seconds),
    {'type': 'skip', 'id': final String id} => SkipRestAction(id),
    _ => null,
  };
}

class CompleteSetAction extends WorkoutAction {
  const CompleteSetAction(this.setId);
  final String setId;
}

class AdjustRestAction extends WorkoutAction {
  const AdjustRestAction(this.restKey, this.seconds);
  final String restKey;
  final int seconds;
}

class SkipRestAction extends WorkoutAction {
  const SkipRestAction(this.restKey);
  final String restKey;
}

typedef WorkoutActionHandler = Future<void> Function(WorkoutAction action);

abstract interface class WorkoutNotificationService {
  /// False where the platform has no such notification.
  bool get isSupported;

  /// Makes this isolate the owner of the workout. From now on it receives all
  /// button taps. Completes when no background handler uses the database.
  Future<void> attach({
    required WorkoutActionHandler onAction,
    required VoidCallback onOpen,
  });

  Future<void> show(WorkoutNotification content);
  Future<void> cancel();
}

WorkoutNotificationService platformWorkoutNotifications() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidWorkoutNotificationService()
        : const NoWorkoutNotificationService();

class NoWorkoutNotificationService implements WorkoutNotificationService {
  const NoWorkoutNotificationService();

  @override
  bool get isSupported => false;
  @override
  Future<void> attach({
    required WorkoutActionHandler onAction,
    required VoidCallback onOpen,
  }) async {}
  @override
  Future<void> show(WorkoutNotification content) async {}
  @override
  Future<void> cancel() async {}
}

/// Talks to `LiveNotification.kt`. Never throws, because the logger must work
/// without notifications.
class AndroidWorkoutNotificationService implements WorkoutNotificationService {
  static const channel = MethodChannel('yakada/live_notification');

  @override
  bool get isSupported => true;

  @override
  Future<void> attach({
    required WorkoutActionHandler onAction,
    required VoidCallback onOpen,
  }) {
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'action':
          final action = WorkoutAction.fromMap(call.arguments as Map);
          if (action != null) await onAction(action);
        case 'open':
          onOpen();
        default:
          throw MissingPluginException();
      }
    });
    return _call('attach');
  }

  /// Runs all waiting taps in a background isolate, then returns.
  Future<void> drain(WorkoutActionHandler onAction) async {
    while (true) {
      final next = await channel.invokeMapMethod<Object?, Object?>('next');
      if (next == null) return;
      try {
        final action = WorkoutAction.fromMap(next);
        if (action != null) await onAction(action);
      } catch (error) {
        debugPrint('Workout action failed: $error');
      }
    }
  }

  /// Lets the platform destroy the background isolate.
  Future<void> finishBackground() => _call('done');

  @override
  Future<void> show(WorkoutNotification content) =>
      _call('show', jsonEncode(content.toJson()));

  @override
  Future<void> cancel() => _call('cancel');

  Future<void> _call(String method, [Object? arguments]) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } catch (error) {
      debugPrint('Workout notification failed: $error');
    }
  }
}
