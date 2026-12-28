import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../shared/shared.dart';
import '../application/live_events.dart';
import '../application/live_workout_controller.dart';
import '../application/rest_timer_controller.dart';
import '../widgets/rest_dock.dart';
import '../widgets/second_ticker.dart';

/// Resumes or discards the active workout. Renders nothing without one.
class MinimisedWorkoutBar extends ConsumerStatefulWidget {
  const MinimisedWorkoutBar({super.key});

  @override
  ConsumerState<MinimisedWorkoutBar> createState() =>
      _MinimisedWorkoutBarState();
}

class _MinimisedWorkoutBarState extends ConsumerState<MinimisedWorkoutBar> {
  bool _restIsOver = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onEvent(LiveEvent? event) {
    if (event is! RestOverEvent) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _restIsOver = false);
    });
    setState(() => _restIsOver = true);
  }

  Future<void> _discard() async {
    final controller = ref.read(liveWorkoutProvider.notifier);
    final confirmed = await confirmDialog(
      context,
      title: 'Discard this workout?',
      message: 'This deletes everything you logged in it.',
      confirmLabel: 'Discard',
      isDestructive: true,
    );
    if (confirmed) await controller.discard();
  }

  void _open() {
    Haptics.selection();
    openLiveWorkout(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveEventProvider, (_, next) => _onEvent(next));
    final workout = ref.watch(
      liveWorkoutProvider.select(
        (s) => switch (s.valueOrNull?.workout) {
          null => null,
          final w => (title: w.title, clock: w.clock),
        },
      ),
    );
    if (workout == null) return const SizedBox.shrink();
    final rest = ref.watch(restTimerProvider);
    return InkBlock(
      builder: (context) {
        final tokens = context.tokens;
        final status = context.textStyles.titleSmall;
        return GestureDetector(
          onVerticalDragEnd: (d) {
            if (d.velocity.pixelsPerSecond.dy < -200) _open();
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rest != null)
                RestProgress(
                  endsAt: rest.endsAt,
                  totalSeconds: rest.totalSeconds,
                )
              else
                SizedBox(
                  height: 3,
                  width: double.infinity,
                  child: ColoredBox(color: tokens.accent),
                ),
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      hint: 'Resume workout',
                      child: InkWell(
                        onTap: _open,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Gap.l,
                            Gap.s,
                            Gap.s,
                            Gap.s,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.keyboard_arrow_up, color: tokens.text),
                              const SizedBox(width: Gap.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      workout.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.textStyles.bodySmall
                                          ?.copyWith(color: tokens.textMuted),
                                    ),
                                    if (rest != null)
                                      Row(
                                        children: [
                                          Text('Rest ', style: status),
                                          RemainingText(
                                            rest.endsAt,
                                            style: status,
                                          ),
                                        ],
                                      )
                                    else if (_restIsOver)
                                      Text('Rest is over', style: status)
                                    else
                                      ElapsedText(
                                        workout.clock,
                                        style: status?.copyWith(
                                          color:
                                              workout.clock.isRunning
                                                  ? null
                                                  : tokens.textMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Discard workout',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _discard,
                  ),
                  const SizedBox(width: Gap.xs),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
