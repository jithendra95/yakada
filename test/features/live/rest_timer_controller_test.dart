import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/data/providers.dart';
import 'package:yakada/domain/domain.dart';
import 'package:yakada/features/live/application/live_events.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_env.dart';
import 'live_env.dart';

void main() {
  late TestEnv env;

  /// Runs in fake time, so timers fire without waiting.
  void timerTest(String name, Future<void> Function(WidgetTester t) body) =>
      testWidgets(name, (tester) async {
        env = await createLiveEnv();
        await body(tester);
        await env.dispose();
        await tester.pump(Duration.zero);
      });

  Future<void> pass(WidgetTester tester, Duration time) async {
    env.advance(time);
    await tester.pump(time);
    await env.settle();
  }

  void check(int exercise, [int set = 0]) {
    final id = env.setId(exercise, set);
    env.type(id, kg: 50, reps: 5);
    env.live.toggleComplete(id);
  }

  timerTest('a check starts the rest, saves it, and schedules it', (_) async {
    await env.openWith([bench]);
    check(0);
    await env.settle();
    final endsAt = env.now.add(const Duration(seconds: 90));
    expect(env.restState!.endsAt, endsAt);
    expect((await env.active.loadRestTimer())!.endsAt, endsAt);
    expect(env.notifications.pending!.endsAt, endsAt);
    expect(env.notifications.pending!.exerciseName, bench.name);
    expect(env.notifications.permissionRequests, 1);
  });

  timerTest('the exercise duration wins, and off starts nothing', (_) async {
    final live = await env.openWith([bench, squat]);
    await env.run(env.live.setRest(live.exerciseOrder[0], 180));
    await env.run(env.live.setRest(live.exerciseOrder[1], 0));
    check(0);
    expect(env.restState!.totalSeconds, 180);
    check(1);
    expect(env.restState, isNull);
    expect((await env.exercises.getById(bench.id))!.restSeconds, 180);
  });

  timerTest('±15 s moves the end and the notification', (_) async {
    await env.openWith([bench]);
    check(0);
    env.rest.adjust(15);
    await env.settle();
    final endsAt = env.now.add(const Duration(seconds: 105));
    expect(env.restState!.endsAt, endsAt);
    expect(env.notifications.pending!.endsAt, endsAt);
    env.advance(const Duration(seconds: 95));
    env.rest.adjust(-15);
    await env.settle();
    expect(env.restState, isNull);
    expect(env.notifications.pending, isNull);
    expect(await env.active.loadRestTimer(), isNull);
  });

  timerTest('a new sound, level, or vibration replaces the alert', (_) async {
    await env.openWith([bench]);
    final settings = env.container.read(settingsProvider.notifier);
    await env.run(
      settings.update((s) => s.copyWith(soundLevel: SoundLevel.high)),
    );
    expect(env.notifications.history, isEmpty);

    check(0);
    await env.settle();
    final endsAt = env.notifications.pending!.endsAt;
    expect(env.notifications.history, hasLength(1));

    await env.run(
      settings.update((s) => s.copyWith(soundLevel: SoundLevel.low)),
    );
    expect(env.notifications.pending!.level, SoundLevel.low);
    await env.run(
      settings.update((s) => s.copyWith(restSound: RestSound.bell)),
    );
    expect(env.notifications.pending!.sound, RestSound.bell);
    await env.run(settings.update((s) => s.copyWith(vibrate: !s.vibrate)));
    expect(env.notifications.pending!.vibrate, isFalse);
    expect(env.notifications.pending!.endsAt, endsAt);
    expect(env.notifications.history, hasLength(4));

    await env.run(settings.update((s) => s.copyWith(defaultRestSeconds: 30)));
    expect(env.notifications.history, hasLength(4));
  });

  timerTest('an uncheck cancels only its own timer', (_) async {
    await env.openWith([bench, squat]);
    check(0);
    check(1);
    env.live.toggleComplete(env.setId(0));
    expect(env.restState, isNotNull);
    env.live.toggleComplete(env.setId(1));
    await env.settle();
    expect(env.restState, isNull);
    expect(env.notifications.pending, isNull);
  });

  timerTest('no rest before a drop set or inside a superset round', (_) async {
    final live = await env.openWith([bench, squat]);
    env.type(env.setId(0), kg: 50, reps: 5);
    final drop = env.live.addSet(live.exerciseOrder[0])!;
    env.live.setType(drop, SetType.drop);
    check(0);
    expect(env.restState, isNull);
    env.live.toggleComplete(drop);
    expect(env.restState, isNotNull);

    env.rest.skip();
    env.live.toggleComplete(env.setId(0));
    env.live.toggleComplete(drop);
    env.live.groupSuperset(live.exerciseOrder[0], live.exerciseOrder[1]);
    env.live.toggleComplete(env.setId(0));
    env.live.toggleComplete(drop);
    expect(env.restState, isNull);
    check(1);
    expect(env.restState, isNotNull);
  });

  timerTest('at zero in the foreground it alerts once', (tester) async {
    await env.openWith([bench]);
    final events = <LiveEvent?>[];
    env.container.listen(liveEventProvider, (_, e) => events.add(e));
    check(0);
    await env.settle();
    await pass(tester, const Duration(seconds: 90));
    expect(env.restState, isNull);
    expect(events, [isA<RestOverEvent>()]);
    expect(await env.active.loadRestTimer(), isNull);
    // The scheduled notification makes the sound, so it stays.
    expect(env.notifications.pending, isNotNull);
  });

  timerTest('an expired alert clears on discard', (tester) async {
    await env.openWith([bench]);
    check(0);
    await env.settle();
    await pass(tester, const Duration(seconds: 90));
    expect(env.notifications.pending, isNotNull);
    await env.run(env.live.discard());
    expect(env.notifications.pending, isNull);
  });

  timerTest('an expired alert clears on finish', (tester) async {
    await env.openWith([bench]);
    check(0);
    await env.settle();
    await pass(tester, const Duration(seconds: 90));
    await env.run(
      env.live.finish(
        FinishInput(title: 'T', startedAt: env.now, durationS: 90),
      ),
    );
    expect(env.notifications.pending, isNull);
  });

  timerTest('a set without rest clears an expired alert', (tester) async {
    final live = await env.openWith([bench, squat]);
    await env.run(env.live.setRest(live.exerciseOrder[1], 0));
    check(0);
    await env.settle();
    await pass(tester, const Duration(seconds: 90));
    expect(env.notifications.pending, isNotNull);
    check(1);
    await env.settle();
    expect(env.notifications.pending, isNull);
  });

  timerTest('at zero in the background it clears silently', (tester) async {
    await env.openWith([bench]);
    final events = <LiveEvent?>[];
    env.container.listen(liveEventProvider, (_, e) => events.add(e));
    check(0);
    await env.settle();
    env.lifecycle.set(AppLifecycleState.paused);
    await pass(tester, const Duration(seconds: 90));
    expect(env.restState, isNull);
    expect(env.notifications.pending, isNotNull);
    env.lifecycle.set(AppLifecycleState.resumed);
    await env.settle();
    expect(events, isEmpty);
  });

  timerTest('an expiry while suspended clears on resume', (tester) async {
    await env.openWith([bench]);
    final events = <LiveEvent?>[];
    env.container.listen(liveEventProvider, (_, e) => events.add(e));
    check(0);
    await env.settle();
    env.lifecycle.set(AppLifecycleState.paused);
    // The clock moves, but a suspended isolate fires no timers.
    env.advance(const Duration(minutes: 5));
    env.lifecycle.set(AppLifecycleState.resumed);
    await env.settle();
    expect(env.restState, isNull);
    expect(events, isEmpty);
  });

  timerTest('a cold start drops an expired timer without an alert', (_) async {
    final id = await env.active.startEmpty();
    await env.active.saveRestTimer(
      RestTimerState(
        workoutId: id,
        workoutExerciseId: 'gone',
        endsAt: env.now.subtract(const Duration(seconds: 1)),
        totalSeconds: 90,
      ),
    );
    final events = <LiveEvent?>[];
    env.container.listen(liveEventProvider, (_, e) => events.add(e));
    env.advance(const Duration(minutes: 1));
    await env.open();
    expect(env.restState, isNull);
    expect(await env.active.loadRestTimer(), isNull);
    expect(events, isEmpty);
  });

  timerTest('a new workout does not inherit the timer', (_) async {
    await env.openWith([bench]);
    check(0);
    await env.settle();
    await env.active.discard();
    await env.active.startEmpty();
    await env.settle();
    expect(env.restState, isNull);
    expect(env.container.read(activeWorkoutIdProvider).value, isNotNull);
  });
}
