import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/services/notifications/local_notification_service.dart';
import 'package:yakada/services/notifications/workout_notification_service.dart';

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alerts = AndroidWorkoutNotificationService.channel;

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Map<String, FutureOr<Object?> Function(MethodCall)> answers;

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    answers = {'initialize': (_) => true};
    for (final channel in [_plugin, _alerts]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return answers[call.method]?.call(call);
      });
    }
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    for (final channel in [_plugin, _alerts]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  Future<void> schedule(
    LocalNotificationService service, {
    Duration rest = const Duration(minutes: 1),
    SoundLevel level = SoundLevel.normal,
  }) => service.scheduleRestEnd(
    endsAt: DateTime.now().add(rest),
    exerciseName: 'Bench Press',
    sound: RestSound.bell,
    level: level,
    vibrate: true,
  );
  List<Map<String, Object?>> scheduled() => [
    for (final c in calls)
      if (c.method == 'scheduleAlert')
        jsonDecode(c.arguments as String) as Map<String, Object?>,
  ];
  List<String> methods() => [for (final c in calls) c.method];

  test('Android gets the end, the sound, and the vibration', () async {
    final endsAt = DateTime.now().add(const Duration(minutes: 2));
    await LocalNotificationService().scheduleRestEnd(
      endsAt: endsAt,
      exerciseName: 'Bench Press',
      sound: RestSound.bell,
      level: SoundLevel.high,
      vibrate: false,
    );
    expect(scheduled().single, {
      'endsAt': endsAt.millisecondsSinceEpoch,
      'text': 'Bench Press',
      'sound': 'rest_bell_high',
      'vibrate': false,
    });
    expect(methods(), isNot(contains('zonedSchedule')));
  });

  test('volume off sends no sound', () async {
    await schedule(LocalNotificationService(), level: SoundLevel.off);
    expect(scheduled().single['sound'], isNull);
  });

  test('an update removes the alert that 0.2.0 scheduled', () async {
    await LocalNotificationService().init();
    expect(methods(), contains('cancel'));
  });

  test('a past end time only clears the pending alert', () async {
    await schedule(
      LocalNotificationService(),
      rest: const Duration(seconds: -1),
    );
    expect(methods(), contains('cancelAlert'));
    expect(scheduled(), isEmpty);
  });

  test('a cancel never overtakes a slow schedule', () async {
    final gate = Completer<void>();
    answers['scheduleAlert'] = (_) => gate.future;
    final service = LocalNotificationService();
    final pending = schedule(service);
    final cancelled = service.cancelRest();
    await pumpEventQueue();
    expect(methods().last, 'scheduleAlert');
    gate.complete();
    await Future.wait([pending, cancelled]);
    expect(methods().last, 'cancelAlert');
  });

  test('platform errors never reach the timer', () async {
    for (final method in [
      'scheduleAlert',
      'cancelAlert',
      'requestNotificationsPermission',
    ]) {
      answers[method] = (_) => throw PlatformException(code: 'error');
    }
    final service = LocalNotificationService();
    await schedule(service);
    await service.cancelRest();
    expect(await service.requestPermission(), isFalse);
  });

  test('a denied permission returns false', () async {
    answers['requestNotificationsPermission'] = (_) => false;
    expect(await LocalNotificationService().requestPermission(), isFalse);
  });

  test('a failed start retries with the next alert', () async {
    var first = true;
    answers['initialize'] = (_) {
      if (!first) return true;
      first = false;
      throw PlatformException(code: 'invalid_icon');
    };
    final service = LocalNotificationService();
    await expectLater(service.init(), throwsA(isA<PlatformException>()));
    await schedule(service);
    expect(scheduled(), hasLength(1));
  });
}
