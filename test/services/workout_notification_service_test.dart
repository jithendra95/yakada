import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/main.dart' show workoutActionsMain;
import 'package:yakada/services/notifications/workout_notification_service.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = AndroidWorkoutNotificationService.channel;
  final service = AndroidWorkoutNotificationService();
  final calls = <MethodCall>[];
  Object? Function(MethodCall call) answer = (_) => null;

  setUp(() {
    calls.clear();
    answer = (_) => null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  final content = WorkoutNotification(
    workout: 'Push',
    title: 'Bench',
    text: 'Next: Set 1 of 2',
    nextSetId: 'a',
    rest: (key: '7', endsAt: DateTime.fromMillisecondsSinceEpoch(9000)),
  );

  test('sends the JSON that Kotlin stores', () async {
    await service.show(content);
    expect(jsonDecode(calls.single.arguments as String), {
      'workout': 'Push',
      'title': 'Bench',
      'text': 'Next: Set 1 of 2',
      'last': null,
      'startedAt': null,
      'nextSetId': 'a',
      'rest': {'key': '7', 'endsAt': 9000},
    });
  });

  test('a release build keeps the background entry point', () {
    // Kotlin starts it by name, so `main.dart` must reach its library.
    expect(workoutActionsMain, isNotNull);
  });

  test('platform errors never reach the logger', () async {
    answer = (_) => throw PlatformException(code: 'error');
    await service.show(content);
    await service.cancel();
    expect(calls, hasLength(2));
  });

  test('drains taps in order, past one that fails', () async {
    final taps = [
      {'type': 'complete', 'id': 'a', 'seconds': 0},
      {'type': 'unknown', 'id': 'x', 'seconds': 0},
      {'type': 'adjust', 'id': '7', 'seconds': -15},
      {'type': 'skip', 'id': '7', 'seconds': 0},
    ];
    answer = (_) => taps.isEmpty ? null : taps.removeAt(0);
    final seen = <WorkoutAction>[];
    await service.drain((action) async {
      seen.add(action);
      if (action is CompleteSetAction) throw StateError('Gone');
    });
    expect((seen[0] as CompleteSetAction).setId, 'a');
    expect((seen[1] as AdjustRestAction).seconds, -15);
    expect((seen[2] as SkipRestAction).restKey, '7');
    expect(seen, hasLength(3));
  });
}
