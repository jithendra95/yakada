import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

/// The settings that matter during a workout.
Future<void> showWorkoutSettingsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _WorkoutSettingsSheet(),
    );

class _WorkoutSettingsSheet extends ConsumerWidget {
  const _WorkoutSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    void update(AppSettings Function(AppSettings s) change) {
      Haptics.selection();
      notifier.update(change);
    }

    Widget toggle(
      String title,
      bool value,
      AppSettings Function(AppSettings s, bool on) change, {
      String? subtitle,
    }) => SwitchListTile(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      value: value,
      onChanged: (on) => update((s) => change(s, on)),
    );

    final rest = settings.defaultRestSeconds;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
              child: Text(
                'Workout settings',
                style: context.textStyles.titleLarge,
              ),
            ),
            ListTile(
              title: const Text('Default rest time'),
              subtitle: const Text('For exercises without their own time'),
              trailing: Text(
                rest == 0 ? 'Off' : formatDuration(rest),
                style: context.textStyles.titleSmall,
              ),
              onTap: () async {
                final seconds = await showDurationPicker(
                  context,
                  title: 'Default rest time',
                  initialSeconds: rest,
                  allowOff: true,
                  secondInterval: 5,
                );
                if (seconds != null) {
                  update((s) => s.copyWith(defaultRestSeconds: seconds));
                }
              },
            ),
            ListTile(
              title: const Text('Weight unit'),
              trailing: SegmentedButton<WeightUnit>(
                showSelectedIcon: false,
                segments: [
                  for (final unit in WeightUnit.values)
                    ButtonSegment(value: unit, label: Text(unit.label)),
                ],
                selected: {settings.weightUnit},
                onSelectionChanged:
                    (s) => update((v) => v.copyWith(weightUnit: s.first)),
              ),
            ),
            toggle(
              'Previous values from the same routine',
              settings.previousMode == PreviousMode.sameRoutine,
              (s, on) => s.copyWith(
                previousMode:
                    on ? PreviousMode.sameRoutine : PreviousMode.anyWorkout,
              ),
              subtitle: 'Off uses the last time in any workout',
            ),
            toggle(
              'RPE column',
              settings.rpeEnabled,
              (s, on) => s.copyWith(rpeEnabled: on),
            ),
            toggle(
              'Stopwatch for timed sets',
              settings.inlineStopwatch,
              (s, on) => s.copyWith(inlineStopwatch: on),
            ),
            toggle(
              'Scroll to the next superset exercise',
              settings.smartSupersetScroll,
              (s, on) => s.copyWith(smartSupersetScroll: on),
            ),
            toggle(
              'Record highlight',
              settings.liveRecordBanner,
              (s, on) => s.copyWith(liveRecordBanner: on),
            ),
            toggle(
              'Keep the screen on',
              settings.keepAwake,
              (s, on) => s.copyWith(keepAwake: on),
            ),
            ListTile(
              title: const Text('All settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(context);
                GoRouter.of(context).push(Routes.settings);
              },
            ),
          ],
        ),
      ),
    );
  }
}
