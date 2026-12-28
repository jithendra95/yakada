import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../domain/models/enums.dart';
import '../features/live/application/live_events.dart';
import '../shared/launch/live_navigation.dart';
import '../shared/theme/app_theme.dart';
import 'router.dart';
import 'routes.dart';

class YakadaApp extends ConsumerStatefulWidget {
  const YakadaApp({super.key, this.initialLocation = Routes.home});

  final String initialLocation;

  @override
  ConsumerState<YakadaApp> createState() => _YakadaAppState();
}

class _YakadaAppState extends ConsumerState<YakadaApp> {
  late final _router = createRouter(initialLocation: widget.initialLocation);

  @override
  void initState() {
    super.initState();
    unawaited(_resumeActiveWorkout());
    ref.listenManual(openLoggerProvider, (_, _) => _openLogger());
  }

  Future<void> _openLogger() async {
    final id = await ref.read(activeWorkoutIdProvider.future);
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (id != null && context != null && context.mounted) {
      openLiveWorkout(context);
    }
  }

  /// Reopens the live workout after a cold start. Home stays below it.
  Future<void> _resumeActiveWorkout() async {
    final id = await ref.read(activeWorkoutIdProvider.future);
    if (id == null || !mounted || widget.initialLocation != Routes.home) return;
    unawaited(_router.push(Routes.live));
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    return MaterialApp.router(
      title: 'Yakada',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: switch (theme) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.light => ThemeMode.light,
        ThemePreference.dark => ThemeMode.dark,
      },
      routerConfig: _router,
      builder:
          (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.overlayStyle(Theme.of(context).brightness),
            child: child!,
          ),
    );
  }
}
