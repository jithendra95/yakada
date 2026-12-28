import '../../domain/models/enums.dart';

abstract interface class NotificationService {
  /// Prepares the plugin. Does not ask for permission.
  Future<void> init();

  /// Returns true if the user allows notifications.
  Future<bool> requestPermission();

  /// Replaces any pending rest alert.
  Future<void> scheduleRestEnd({
    required DateTime endsAt,
    required String exerciseName,
    required RestSound sound,
    required SoundLevel level,
    required bool vibrate,
  });
  Future<void> cancelRest();
}

/// Base name of the sound file, without extension. The same name works for
/// `assets/sounds/<name>.wav` and `res/raw/<name>.wav`. Null when muted.
String? restSoundName(RestSound sound, SoundLevel level) =>
    level == SoundLevel.off ? null : 'rest_${sound.name}_${level.name}';
