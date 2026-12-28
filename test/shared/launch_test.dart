import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/shared/shared.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  /// A small router keeps these tests independent of the feature screens.
  Future<void> pumpHost(
    WidgetTester tester, {
    void Function(List<String>?)? onPicked,
  }) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await env.dispose();
    });
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder:
              (_, _) => Scaffold(
                body: Consumer(
                  builder:
                      (context, ref, _) => Column(
                        children: [
                          TextButton(
                            onPressed:
                                () => WorkoutLauncher.startRoutine(
                                  context,
                                  ref,
                                  'r1',
                                ),
                            child: const Text('Start'),
                          ),
                          TextButton(
                            onPressed:
                                () async => onPicked?.call(
                                  await pickExercises(context),
                                ),
                            child: const Text('Pick'),
                          ),
                        ],
                      ),
                ),
              ),
        ),
        GoRoute(path: Routes.live, builder: (_, _) => const Text('LIVE')),
        GoRoute(
          path: '/exercise-picker',
          builder:
              (context, _) => TextButton(
                onPressed: () => context.pop(['b', 'a']),
                child: const Text('Done'),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: env.container,
        child: MaterialApp.router(
          theme: ThemeData(extensions: const [AppTokens.dark]),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> prepare() async {
    env = await TestEnv.create();
    await env.routines.save(makeRoutine({bench: 1}));
  }

  testWidgets('starts directly without an active workout', (tester) async {
    await prepare();
    await pumpHost(tester);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('LIVE'), findsOneWidget);
    expect((await env.active.load())!.workout.routineId, 'r1');
  });

  for (final (label, opensLive, startsNew) in [
    ('Resume workout', true, false),
    ('Discard and start new', true, true),
    ('Cancel', false, false),
  ]) {
    testWidgets('with an active workout: $label', (tester) async {
      await prepare();
      final old = await env.active.startEmpty();
      await pumpHost(tester);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('LIVE'), opensLive ? findsOneWidget : findsNothing);
      expect((await env.active.load())!.workout.id != old, startsNew);
      expect(env.notifications.cancelCalls, startsNew ? 1 : 0);
    });
  }

  testWidgets('a failed start shows a message', (tester) async {
    // The routine is gone.
    env = await TestEnv.create();
    await pumpHost(tester);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('LIVE'), findsNothing);
    expect(find.text('Could not start the workout. Try again.'), findsOne);
  });

  testWidgets('a failed start after a discard shows a message', (tester) async {
    await prepare();
    await env.active.startEmpty();
    await pumpHost(tester);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await env.routines.delete('r1');
    await tester.tap(find.text('Discard and start new'));
    await tester.pumpAndSettle();
    expect(find.text('LIVE'), findsNothing);
    expect(find.text('Could not start the workout. Try again.'), findsOne);
  });

  testWidgets('the picker returns IDs in order', (tester) async {
    await prepare();
    List<String>? picked;
    await pumpHost(tester, onPicked: (ids) => picked = ids);
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(picked, ['b', 'a']);
  });
}
