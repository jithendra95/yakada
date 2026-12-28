import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models/enums.dart';
import 'notification_service.dart';
import 'workout_notification_service.dart';

/// Schedules the rest alert with the system, so it fires while the app is in
/// the background or closed. iOS uses the plugin. On Android, `RestAlert.kt`
/// rings, because a notification sound is silent when the ringer is off.
///
/// Scheduling never throws: the in-app timer must work without notifications.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _restId = 1;
  static const _android = AndroidWorkoutNotificationService.channel;

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;
  Future<void> _queue = Future.value();

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

  @override
  Future<void> init() async {
    final ready = _ready ??= _init();
    try {
      await ready;
    } catch (_) {
      // The next call tries again.
      _ready = null;
      rethrow;
    }
  }

  Future<void> _init() async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await installRestSounds(await getLibraryDirectory());
    }
    // Version 0.2.0 scheduled the alert here on Android too.
    if (_isAndroid) await _plugin.cancel(_restId);
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await init();
      if (_isAndroid) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await _ios?.requestPermissions(alert: true, sound: true) ?? false;
    } catch (error) {
      debugPrint('Notification permission request failed: $error');
      return false;
    }
  }

  @override
  Future<void> scheduleRestEnd({
    required DateTime endsAt,
    required String exerciseName,
    required RestSound sound,
    required SoundLevel level,
    required bool vibrate,
  }) => _enqueue(() async {
    await _cancel();
    if (!endsAt.isAfter(DateTime.now())) return;
    final file = restSoundName(sound, level);
    if (_isAndroid) {
      return _android.invokeMethod(
        'scheduleAlert',
        jsonEncode({
          'endsAt': endsAt.millisecondsSinceEpoch,
          'text': exerciseName,
          'sound': file,
          'vibrate': vibrate,
        }),
      );
    }
    await _plugin.zonedSchedule(
      _restId,
      'Rest is over',
      exerciseName,
      // An absolute instant needs no local timezone.
      tz.TZDateTime.from(endsAt, tz.UTC),
      NotificationDetails(
        iOS: DarwinNotificationDetails(
          // The live logger shows its own banner while the app is open.
          presentAlert: false,
          presentBanner: false,
          presentList: false,
          presentBadge: false,
          presentSound: file != null,
          sound: file == null ? null : '$file.wav',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  });

  @override
  Future<void> cancelRest() => _enqueue(_cancel);

  Future<void> _cancel() =>
      _isAndroid
          ? _android.invokeMethod('cancelAlert')
          : _plugin.cancel(_restId);

  /// Runs calls one after another. Otherwise a cancel could overtake a slow
  /// schedule and leave an alert behind.
  Future<void> _enqueue(Future<void> Function() action) =>
      _queue = _queue.then((_) async {
        try {
          await init();
          await action();
        } catch (error) {
          debugPrint('Rest notification failed: $error');
        }
      });
}

/// Copies the sounds to `Sounds` in [library]. iOS plays custom notification
/// sounds only from there or from the bundle.
@visibleForTesting
Future<void> installRestSounds(Directory library) async {
  final folder = Directory(p.join(library.path, 'Sounds'));
  await folder.create(recursive: true);
  for (final sound in RestSound.values) {
    for (final level in SoundLevel.values) {
      final name = restSoundName(sound, level);
      if (name == null) continue;
      final data = await rootBundle.load('assets/sounds/$name.wav');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final file = File(p.join(folder.path, '$name.wav'));
      // An update can change a sound but not its length.
      if (await file.exists() && listEquals(await file.readAsBytes(), bytes)) {
        continue;
      }
      await file.writeAsBytes(bytes);
    }
  }
}
