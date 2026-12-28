import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_workout_controller.dart';
import '../application/rest_timer_controller.dart';
import '../sheets/rest_sheet.dart';
import '../sheets/workout_time_sheet.dart';
import 'drag_to_minimise.dart';
import 'live_scope.dart';
import 'second_ticker.dart';

/// Minimise, rest timer, and Finish, above the totals of the workout.
class LiveHeader extends ConsumerWidget {
  const LiveHeader({
    super.key,
    required this.onMinimise,
    required this.onFinish,
  });

  final VoidCallback onMinimise;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final title = ref.watch(
      liveWorkoutProvider.select((s) => s.valueOrNull?.workout.title),
    );
    return Material(
      color: tokens.bar,
      child: SafeArea(
        bottom: false,
        child: DragToMinimise(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: Gap.xs),
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: Gap.xs, right: Gap.m),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Minimise',
                      icon: const Icon(Icons.keyboard_arrow_down, size: 24),
                      onPressed: onMinimise,
                    ),
                    Expanded(
                      child: Text(
                        title ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textStyles.titleMedium,
                      ),
                    ),
                    const _RestShortcut(),
                    const SizedBox(width: Gap.s),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                      ),
                      onPressed: onFinish,
                      child: const Text('Finish'),
                    ),
                  ],
                ),
              ),
              const _Totals(),
              const Divider(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Starts a rest by hand, or shows the running one.
class _RestShortcut extends ConsumerWidget {
  const _RestShortcut();

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    Haptics.selection();
    final live = ref.read(liveWorkoutProvider).valueOrNull;
    if (live == null) return;
    // The next open set belongs to the exercise the lifter rests for.
    final next = live.items.where((e) => e.sets.any((s) => !s.isCompleted));
    final item = next.firstOrNull ?? live.items.lastOrNull;
    final usual =
        item == null
            ? ref.read(settingsProvider).defaultRestSeconds
            : ref
                .read(liveWorkoutProvider.notifier)
                .restSecondsOf(live.exercises[item.id]!);
    final timer = ref.read(restTimerProvider.notifier);
    final seconds = await showStartRestSheet(context, usual: usual);
    if (seconds == null) return;
    timer.start(
      workoutId: live.workout.id,
      workoutExerciseId: item?.id ?? '',
      seconds: seconds,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final timer = ref.watch(restTimerProvider);
    if (timer == null) {
      return IconButton(
        tooltip: 'Rest timer',
        icon: const Icon(Icons.timer_outlined),
        onPressed: () => _start(context, ref),
      );
    }
    // The dock at the bottom shows the time too, except above the keyboard.
    return ListenableBuilder(
      listenable: LiveScope.of(context).inputs,
      builder:
          (context, child) =>
              LiveScope.of(context).inputs.focused == null
                  ? const SizedBox.shrink()
                  : child!,
      child: Semantics(
        label: 'Rest time left',
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: Gap.m),
          decoration: BoxDecoration(
            color: tokens.raised,
            borderRadius: BorderRadius.circular(Radii.l),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.timer_outlined, size: 16, color: tokens.accent),
              const SizedBox(width: Gap.xs),
              RemainingText(
                timer.endsAt,
                style: context.textStyles.titleSmall?.copyWith(
                  color: tokens.accentText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Totals extends ConsumerWidget {
  const _Totals();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final includeWarmups = ref.watch(
      settingsProvider.select((s) => s.includeWarmups),
    );
    final (clock, volume, sets) = ref.watch(
      liveWorkoutProvider.select((s) {
        final live = s.valueOrNull;
        return (
          live?.workout.clock ?? const SessionClock(),
          live?.totals.volumeKg(includeWarmups: includeWarmups) ?? 0.0,
          live?.totals.sets(includeWarmups: includeWarmups) ?? 0,
        );
      }),
    );
    final tokens = context.tokens;
    final value = context.textStyles.titleSmall;
    final format = ref.watch(formattersProvider);
    Widget stat(String label, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: context.textStyles.labelMedium?.copyWith(
            color: tokens.textMuted,
          ),
        ),
        child,
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.s),
              onTap: () => showWorkoutTimeSheet(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: minTouchTarget),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: stat(
                    clock.isRunning ? 'Duration' : 'Paused',
                    Row(
                      children: [
                        ElapsedText(
                          clock,
                          style: value?.copyWith(
                            color:
                                clock.isRunning
                                    ? tokens.accentText
                                    : tokens.textMuted,
                          ),
                        ),
                        if (!clock.isRunning)
                          Padding(
                            padding: const EdgeInsets.only(left: Gap.xs),
                            child: Icon(
                              Icons.pause,
                              size: 16,
                              color: tokens.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: stat(
              'Volume',
              TweenAnimationBuilder<double>(
                tween: Tween(end: volume),
                duration: context.motion(Motion.values),
                curve: Motion.curve,
                builder:
                    (_, shown, _) => Text(
                      format.volume(shown),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: value,
                    ),
              ),
            ),
          ),
          Expanded(child: stat('Sets', Text('$sets', style: value))),
        ],
      ),
    );
  }
}
