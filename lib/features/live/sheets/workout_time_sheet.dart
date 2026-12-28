import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';
import '../widgets/second_ticker.dart';

/// Pauses the clock and changes the duration or the start.
Future<void> showWorkoutTimeSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const _WorkoutTimeSheet(),
    );

/// Picks a past date and time. Returns null if the user cancels.
Future<DateTime?> pickStart(
  BuildContext context, {
  required DateTime initial,
  required DateTime now,
}) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial.isAfter(now) ? now : initial,
    firstDate: DateTime(1970),
    lastDate: now,
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  final picked = DateTime(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  );
  return picked.isAfter(now) ? now : picked;
}

class _WorkoutTimeSheet extends ConsumerWidget {
  const _WorkoutTimeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workout = ref.watch(
      liveWorkoutProvider.select((s) => s.valueOrNull?.workout),
    );
    if (workout == null) return const SizedBox.shrink();
    final format = ref.watch(formattersProvider);
    final controller = ref.read(liveWorkoutProvider.notifier);
    final now = ref.read(clockProvider);
    final isRunning = workout.clock.isRunning;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetTitle(isRunning ? 'Workout time' : 'Workout paused'),
            ElapsedText(
              workout.clock,
              style: context.textStyles.displayLarge?.copyWith(
                color: isRunning ? null : context.tokens.textMuted,
              ),
            ),
            const SizedBox(height: Gap.m),
            PrimaryButton(
              label: isRunning ? 'Pause' : 'Resume',
              tone: ButtonTone.ink,
              icon: isRunning ? Icons.pause : Icons.play_arrow,
              onPressed: () {
                Haptics.selection();
                isRunning ? controller.pause() : controller.resume();
              },
            ),
            const SizedBox(height: Gap.s),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.timer_outlined),
              title: const Text('Change duration'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final seconds = await showDurationPicker(
                  context,
                  title: 'Workout duration',
                  initialSeconds: elapsedSeconds(workout.clock, now()),
                  showHours: true,
                );
                if (seconds != null) controller.setElapsedTime(seconds);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Change start'),
              subtitle: Text(format.dateTime(workout.startedAt)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final start = await pickStart(
                  context,
                  initial: workout.startedAt,
                  now: now(),
                );
                if (start != null) controller.setStart(start);
              },
            ),
          ],
        ),
      ),
    );
  }
}
