import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yakada/app/app.dart';
import 'package:yakada/app/routes.dart';
import 'package:yakada/domain/models/settings.dart';
import 'package:yakada/shared/theme/app_theme.dart';

import 'test_env.dart';

/// Phone-sized surface in logical pixels.
void usePhoneSize(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<TestEnv> _prepare(
  WidgetTester tester,
  AppSettings settings, [
  List<Override> overrides = const [],
]) async {
  usePhoneSize(tester);
  return TestEnv.create(settings: settings, overrides: overrides);
}

/// Turns animations on after [pumpApp]. An exercise demo loops, so
/// `pumpAndSettle` ends only on screens without one.
void useMotion(WidgetTester tester) =>
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();

/// Sends the app to the background and back.
void resumeApp() {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    WidgetsBinding.instance.handleAppLifecycleStateChanged(state);
  }
}

/// Unmounts first, so drift streams close before the test checks for timers.
void _disposeAfter(WidgetTester tester, TestEnv env) => addTearDown(() async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await env.dispose();
});

/// Boots the whole app on a new environment and returns it. Use [prepare] to log
/// data before the first frame.
Future<TestEnv> pumpApp(
  WidgetTester tester, {
  String initialLocation = Routes.home,
  AppSettings settings = const AppSettings(),
  List<Override> overrides = const [],
  Future<void> Function(TestEnv env)? prepare,
}) async {
  // An exercise demo loops, so `pumpAndSettle` would never end.
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final env = await _prepare(tester, settings, overrides);
  _disposeAfter(tester, env);
  await prepare?.call(env);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: env.container,
      child: YakadaApp(initialLocation: initialLocation),
    ),
  );
  await tester.pumpAndSettle();
  return env;
}

/// Pumps one widget with the app theme and all providers, but without routes.
Future<TestEnv> pumpWidgetWithEnv(
  WidgetTester tester,
  Widget child, {
  AppSettings settings = const AppSettings(),
  Brightness brightness = Brightness.dark,
  Future<void> Function(TestEnv env)? prepare,
}) async {
  final env = await _prepare(tester, settings);
  _disposeAfter(tester, env);
  await prepare?.call(env);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: env.container,
      child: MaterialApp(
        theme:
            brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
        home: Scaffold(body: child),
      ),
    ),
  );
  await tester.pump();
  return env;
}
