import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../widgets/settings_tiles.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final hasActiveWorkout =
        ref.watch(activeWorkoutIdProvider).valueOrNull != null;
    void change(AppSettings Function(AppSettings) edit) =>
        ref.read(settingsProvider.notifier).update(edit);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Gap.s),
        children: [
          SettingsGroup(
            title: 'Units',
            footer: 'Units change the display only. Your data stays the same.',
            children: [
              SettingsSegments(
                title: 'Weight',
                options: WeightUnit.values,
                selected: s.weightUnit,
                labelOf: (u) => u.label,
                onSelected: (u) => change((s) => s.copyWith(weightUnit: u)),
              ),
              SettingsSegments(
                title: 'Distance',
                options: DistanceUnit.values,
                selected: s.distanceUnit,
                labelOf: (u) => u.label,
                onSelected: (u) => change((s) => s.copyWith(distanceUnit: u)),
              ),
              SettingsSegments(
                title: 'Body sizes',
                options: LengthUnit.values,
                selected: s.lengthUnit,
                labelOf: (u) => u.label,
                onSelected: (u) => change((s) => s.copyWith(lengthUnit: u)),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Rest timer',
            footer:
                hasActiveWorkout
                    ? 'You can test the alert when no workout is in progress.'
                    : null,
            children: [
              SettingsRow(
                title: 'Default rest',
                value:
                    s.defaultRestSeconds == 0
                        ? 'Off'
                        : formatDuration(s.defaultRestSeconds),
                onTap: () async {
                  final seconds = await showDurationPicker(
                    context,
                    title: 'Default rest',
                    initialSeconds: s.defaultRestSeconds,
                    allowOff: true,
                    secondInterval: 5,
                  );
                  if (seconds != null) {
                    change((s) => s.copyWith(defaultRestSeconds: seconds));
                  }
                },
              ),
              SettingsRow(
                title: 'Sound',
                value: s.restSound.label,
                onTap: () async {
                  final sound = await showActionSheet(
                    context,
                    title: 'Sound',
                    actions: [
                      for (final v in RestSound.values)
                        SheetAction(
                          value: v,
                          label: v.label,
                          isSelected: v == s.restSound,
                        ),
                    ],
                  );
                  if (sound != null) {
                    change((s) => s.copyWith(restSound: sound));
                  }
                },
              ),
              SettingsRow(
                title: 'Volume',
                value: s.soundLevel.label,
                onTap: () async {
                  final level = await showActionSheet(
                    context,
                    title: 'Volume',
                    actions: [
                      for (final v in SoundLevel.values)
                        SheetAction(
                          value: v,
                          label: v.label,
                          isSelected: v == s.soundLevel,
                        ),
                    ],
                  );
                  if (level != null) {
                    change((s) => s.copyWith(soundLevel: level));
                  }
                },
              ),
              SettingsSwitch(
                title: 'Vibration',
                value: s.vibrate,
                onChanged: (v) => change((s) => s.copyWith(vibrate: v)),
              ),
              SettingsRow(
                title: 'Test the alert',
                subtitle: 'Sends a notification after 3 seconds',
                // The app has one rest alert, so a test would replace the
                // alert of a running workout.
                onTap: hasActiveWorkout ? null : () => _testAlert(context, ref),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Workout',
            children: [
              SettingsRow(
                title: 'Previous values',
                subtitle: switch (s.previousMode) {
                  PreviousMode.anyWorkout => 'From any workout',
                  PreviousMode.sameRoutine => 'From the same routine',
                },
                onTap: () async {
                  final mode = await showActionSheet(
                    context,
                    title: 'Previous values',
                    actions: [
                      SheetAction(
                        value: PreviousMode.anyWorkout,
                        label: 'From any workout',
                        subtitle: 'Shows the last time you did the exercise.',
                        isSelected: s.previousMode == PreviousMode.anyWorkout,
                      ),
                      SheetAction(
                        value: PreviousMode.sameRoutine,
                        label: 'From the same routine',
                        subtitle: 'Shows the last time you did the routine.',
                        isSelected: s.previousMode == PreviousMode.sameRoutine,
                      ),
                    ],
                  );
                  if (mode != null) {
                    change((s) => s.copyWith(previousMode: mode));
                  }
                },
              ),
              SettingsSwitch(
                title: 'Keep screen on',
                subtitle: 'While you log a workout',
                value: s.keepAwake,
                onChanged: (v) => change((s) => s.copyWith(keepAwake: v)),
              ),
              SettingsSwitch(
                title: 'RPE',
                subtitle: 'Rate the effort of each set from 6 to 10',
                value: s.rpeEnabled,
                onChanged: (v) => change((s) => s.copyWith(rpeEnabled: v)),
              ),
              SettingsSwitch(
                title: 'Superset scrolling',
                subtitle: 'Moves to the next exercise after each set',
                value: s.smartSupersetScroll,
                onChanged:
                    (v) => change((s) => s.copyWith(smartSupersetScroll: v)),
              ),
              SettingsSwitch(
                title: 'Inline stopwatch',
                subtitle: 'For exercises with a time',
                value: s.inlineStopwatch,
                onChanged: (v) => change((s) => s.copyWith(inlineStopwatch: v)),
              ),
              SettingsSwitch(
                title: 'Record highlight',
                subtitle: 'Flashes a set in gold when it beats a record',
                value: s.liveRecordBanner,
                onChanged:
                    (v) => change((s) => s.copyWith(liveRecordBanner: v)),
              ),
              if (defaultTargetPlatform == TargetPlatform.android)
                SettingsSwitch(
                  title: 'Workout notification',
                  subtitle: 'Shows the timer and the next set',
                  value: s.workoutNotification,
                  onChanged:
                      (v) => change((s) => s.copyWith(workoutNotification: v)),
                ),
              SettingsSwitch(
                title: 'Count warm-up sets',
                subtitle: 'In volume, statistics, and records',
                value: s.includeWarmups,
                onChanged: (v) => change((s) => s.copyWith(includeWarmups: v)),
              ),
              SettingsRow(
                title: 'Calculators',
                subtitle: 'Bars, plates, warm-up sets, rounding',
                onTap: () => context.push(Routes.settingsCalculators),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Appearance',
            children: [
              SettingsSegments(
                title: 'Theme',
                options: ThemePreference.values,
                selected: s.theme,
                labelOf:
                    (v) => switch (v) {
                      ThemePreference.system => 'System',
                      ThemePreference.light => 'Light',
                      ThemePreference.dark => 'Dark',
                    },
                onSelected: (v) => change((s) => s.copyWith(theme: v)),
              ),
              SettingsRow(
                title: 'First day of the week',
                value: _weekday(s.firstWeekday),
                onTap: () async {
                  final day = await showActionSheet(
                    context,
                    title: 'First day of the week',
                    actions: [
                      for (final d in const [
                        DateTime.monday,
                        DateTime.saturday,
                        DateTime.sunday,
                      ])
                        SheetAction(
                          value: d,
                          label: _weekday(d),
                          isSelected: d == s.firstWeekday,
                        ),
                    ],
                  );
                  if (day != null) change((s) => s.copyWith(firstWeekday: day));
                },
              ),
            ],
          ),
          SettingsGroup(
            title: 'Data',
            footer: 'Yakada works offline and keeps all data on this device.',
            children: [
              SettingsRow(
                title: 'Export, backup, and restore',
                onTap: () => context.push(Routes.settingsData),
              ),
              SettingsRow(
                title: 'Open-source licences',
                onTap:
                    () => showLicensePage(
                      context: context,
                      applicationName: 'Yakada',
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _weekday(int day) => switch (day) {
    DateTime.monday => 'Monday',
    DateTime.tuesday => 'Tuesday',
    DateTime.wednesday => 'Wednesday',
    DateTime.thursday => 'Thursday',
    DateTime.friday => 'Friday',
    DateTime.saturday => 'Saturday',
    _ => 'Sunday',
  };

  Future<void> _testAlert(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(notificationServiceProvider);
    final now = ref.read(clockProvider);
    final s = ref.read(settingsProvider);
    final isAllowed = await service.requestPermission();
    messenger.hideCurrentSnackBar();
    if (!isAllowed) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Notifications are off. Turn them on for Yakada in the system '
            'settings. The timer in the app works without them.',
          ),
        ),
      );
      return;
    }
    await service.scheduleRestEnd(
      endsAt: now().add(const Duration(seconds: 3)),
      exerciseName: 'This is a test.',
      sound: s.restSound,
      level: s.soundLevel,
      vibrate: s.vibrate,
    );
    messenger.showSnackBar(
      const SnackBar(content: Text('The alert comes in 3 seconds.')),
    );
  }
}
