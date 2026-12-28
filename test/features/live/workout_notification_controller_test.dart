import 'dart:ui' show AppLifecycleState;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/features/live/application/rest_timer_controller.dart';
import 'package:yakada/features/live/application/workout_notification_controller.dart';
import 'package:yakada/services/notifications/workout_notification_service.dart';

import '../../helpers/fakes.dart';
import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';
import 'live_env.dart';

void main() {
  late TestEnv env;
  late FakeWorkoutNotifications system;

  /// Timers would outlive a plain test, so every test runs on fake time.
  void noticeTest(String name, Future<void> Function(WidgetTester t) body) =>
      testWidgets(name, (tester) async {
        system = FakeWorkoutNotifications();
        env = await createLiveEnv(
          overrides: [
            workoutNotificationServiceProvider.overrideWithValue(system),
          ],
        );
        await body(tester);
        await env.dispose();
        await tester.pump(Duration.zero);
      });

  WorkoutNotificationController notice() =>
      env.container.read(workoutNotificationProvider);
  Future<void> tap(WorkoutAction action) => env.run(notice().handle(action));

  /// Bench with two sets of 80 kg × 8, the first one typed.
  Future<String> start() async {
    notice();
    final live = await env.openWith([bench]);
    env.live.addSet(live.exerciseOrder.single);
    env.type(env.setId(0), kg: 80, reps: 8);
    await env.run(notice().flush());
    await env.settle();
    return env.setId(0);
  }

  noticeTest('shows the next set, then the countdown, then nothing', (t) async {
    final set = await start();
    expect(system.shown!.rest, isNull);
    expect(system.shown!.text, 'Next: Set 1 of 2, 80 kg × 8');
    expect(system.shown!.title, 'Bench Press (Barbell)');
    expect(system.shown!.startedAt, env.now);
    expect(system.shown!.nextSetId, set);

    env.live.toggleComplete(set);
    await env.settle();
    final rest = system.shown!.rest!;
    expect(rest.endsAt, env.now.add(const Duration(seconds: 90)));
    expect(system.shown!.title, 'Bench Press (Barbell)');
    expect(system.shown!.text, 'Next: Set 2 of 2, 80 kg × 8');
    expect(system.shown!.last, isNull);
    // The platform shows this at zero, even without Dart.
    expect(system.shown!.nextSetId, env.setId(0, 1));

    await env.run(env.live.discard());
    await env.settle();
    expect(system.shown, isNull);
  });

  noticeTest('shows what you did last time', (_) async {
    await env.run(
      env.logWorkout([
        makeItem(bench, [makeSet(kg: 100, reps: 5), makeSet(kg: 95, reps: 6)]),
      ]),
    );
    final set = await start();
    expect(system.shown!.last, 'Last time: 100 kg × 5');
    await tap(CompleteSetAction(set));
    expect(system.shown!.last, 'Last time: 95 kg × 6');
  });

  noticeTest('typing sends one update after a pause', (tester) async {
    final set = await start();
    final sent = system.history.length;
    for (final kg in [8.0, 82.0, 82.5]) {
      env.type(set, kg: kg);
    }
    await env.settle();
    expect(system.history, hasLength(sent));
    await tester.pump(WorkoutNotificationController.typingDelay);
    await env.settle();
    expect(system.history, hasLength(sent + 1));
    expect(system.shown!.text, endsWith('82.5 kg × 8'));
  });

  noticeTest('a double tap completes one set and starts one rest', (_) async {
    final set = await start();
    await tap(CompleteSetAction(set));
    final rest = env.restState;
    env.advance(const Duration(seconds: 1));
    await tap(CompleteSetAction(set));
    expect(env.state.completedSets, 1);
    expect(env.restState, rest);
    expect((await env.storedSet(set)).values.weightKg, 80);
    expect(await env.active.loadRestTimer(), rest);
    expect(env.notifications.pending!.endsAt, rest!.endsAt);
    expect(system.shown!.rest!.endsAt, rest.endsAt);
  });

  noticeTest('rest buttons act only on the rest they belong to', (_) async {
    await tap(CompleteSetAction(await start()));
    final old = system.shown!.rest!;
    await tap(AdjustRestAction(old.key, 15));
    await tap(AdjustRestAction(old.key, 15));
    final end = old.endsAt.add(const Duration(seconds: 30));
    expect(system.shown!.rest!.endsAt, end);
    expect(system.shown!.rest!.key, old.key);
    expect(env.notifications.pending!.endsAt, end);

    env.advance(const Duration(seconds: 5));
    await tap(CompleteSetAction(env.setId(0, 1)));
    await tap(SkipRestAction(old.key));
    expect(env.restState, isNotNull);
    await tap(SkipRestAction(system.shown!.rest!.key));
    expect(env.restState, isNull);
    expect(env.notifications.pending, isNull);
    expect(system.shown!.rest, isNull);
    expect(system.shown!.nextSetId, isNull);
  });

  noticeTest('a closed app completes a set from storage alone', (tester) async {
    final set = await start();
    await env.run(env.live.flush());
    // A second container stands for the isolate that handles the tap.
    final background = FakeWorkoutNotifications();
    final container = ProviderContainer(
      parent: null,
      overrides: [
        databaseProvider.overrideWithValue(env.db),
        clockProvider.overrideWithValue(() => env.now),
        notificationServiceProvider.overrideWithValue(env.notifications),
        workoutNotificationServiceProvider.overrideWithValue(background),
      ],
    );
    await env.run(
      container
          .read(workoutNotificationProvider)
          .handle(CompleteSetAction(set)),
    );
    expect((await env.storedSet(set)).isCompleted, isTrue);
    expect((await env.active.loadRestTimer())!.setId, set);
    expect(background.shown!.rest, isNotNull);
    container.read(restTimerProvider.notifier).skip();
    await env.settle();
    container.dispose();
  });

  noticeTest('a relaunch shows no phase before the rest is known', (_) async {
    final set = await start();
    await tap(CompleteSetAction(set));
    system.history.clear();
    env.container.invalidate(workoutNotificationProvider);
    env.container.invalidate(restTimerProvider);
    env.container.invalidate(activeWorkoutIdProvider);
    notice();
    await env.settle();
    await env.run(notice().flush());
    expect(system.history, isNotEmpty);
    expect(system.history.every((n) => n!.rest != null), isTrue);
  });

  noticeTest('the setting removes it and brings it back', (_) async {
    await start();
    final settings = env.container.read(settingsProvider.notifier);
    await env.run(
      settings.update((s) => s.copyWith(workoutNotification: false)),
    );
    await env.settle();
    expect(system.shown, isNull);
    await env.run(
      settings.update((s) => s.copyWith(workoutNotification: true)),
    );
    await env.settle();
    expect(system.shown, isNotNull);
  });

  noticeTest('a paused workout has no running time', (_) async {
    await start();
    env.advance(const Duration(minutes: 2));
    env.live.pause();
    await env.run(notice().flush());
    expect(system.shown!.startedAt, isNull);
    expect(system.shown!.text, startsWith('Paused. '));
    env.advance(const Duration(minutes: 5));
    env.live.resume();
    await env.run(notice().flush());
    expect(
      system.shown!.startedAt,
      env.now.subtract(const Duration(minutes: 2)),
    );
  });

  noticeTest('asks once, only on screen, and shows again if allowed', (
    _,
  ) async {
    env.lifecycle.set(AppLifecycleState.hidden);
    final set = await start();
    expect(env.notifications.permissionRequests, 0);
    env.lifecycle.set(AppLifecycleState.resumed);
    final sent = system.history.length;
    env.live.toggleComplete(set);
    await env.settle();
    expect(env.notifications.permissionRequests, 1);
    expect(system.history.length, greaterThan(sent + 1));
    await tap(SkipRestAction(system.shown!.rest!.key));
    expect(env.notifications.permissionRequests, 1);
  });
}
