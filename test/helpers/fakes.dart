import 'package:yakada/domain/models/enums.dart';
import 'package:yakada/features/exercises/application/exercise_image_store.dart';
import 'package:yakada/services/notifications/notification_service.dart';
import 'package:yakada/services/notifications/workout_notification_service.dart';

typedef ScheduledRest =
    ({
      DateTime endsAt,
      String exerciseName,
      RestSound sound,
      SoundLevel level,
      bool vibrate,
    });

/// Widget tests cannot wait for real file access.
class FakeImageStore implements ExerciseImageStore {
  /// The next paths that [pick] returns.
  final List<String> picks = [];

  /// Paths that a screen no longer needs, in call order.
  final List<String> released = [];
  int deleteAllCalls = 0;

  @override
  Future<String?> pick() async => picks.isEmpty ? null : picks.removeAt(0);

  @override
  Future<void> deleteUnused(Iterable<String> paths) async =>
      released.addAll(paths);

  @override
  Future<void> deleteAll() async => deleteAllCalls++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeNotificationService implements NotificationService {
  bool permission = true;
  int initCalls = 0;
  int permissionRequests = 0;
  int cancelCalls = 0;

  /// The pending alert, if any.
  ScheduledRest? pending;

  /// Every schedule call, oldest first.
  final List<ScheduledRest> history = [];

  @override
  Future<void> init() async => initCalls++;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<void> scheduleRestEnd({
    required DateTime endsAt,
    required String exerciseName,
    required RestSound sound,
    required SoundLevel level,
    required bool vibrate,
  }) async {
    pending = (
      endsAt: endsAt,
      exerciseName: exerciseName,
      sound: sound,
      level: level,
      vibrate: vibrate,
    );
    history.add(pending!);
  }

  @override
  Future<void> cancelRest() async {
    cancelCalls++;
    pending = null;
  }
}

class FakeWorkoutNotifications extends NoWorkoutNotificationService {
  /// What the system shows, or null.
  WorkoutNotification? shown;

  /// Every call, oldest first. Null is a cancel.
  final List<WorkoutNotification?> history = [];

  @override
  bool get isSupported => true;

  @override
  Future<void> show(WorkoutNotification content) async =>
      history.add(shown = content);

  @override
  Future<void> cancel() async => history.add(shown = null);
}
