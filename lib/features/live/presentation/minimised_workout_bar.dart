import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_events.dart';
import '../application/live_workout_controller.dart';
import '../application/rest_timer_controller.dart';
import '../widgets/rest_dock.dart';
import '../widgets/second_ticker.dart';

/// A floating card that resumes or discards the active workout. It takes no
/// space without one.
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
    final rest = ref.watch(restTimerProvider);
    final isActive = workout != null;
    // The switcher keeps the last card, as it was, until it has left.
    return IgnorePointer(
      ignoring: !isActive,
      child: ExcludeSemantics(
        excluding: !isActive,
        child: AnimatedSwitcher(
          duration: context.motion(280),
          reverseDuration: context.motion(200),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder:
              (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: animation.drive(
                    Tween(begin: const Offset(0, 1), end: Offset.zero),
                  ),
                  child: child,
                ),
              ),
          child:
              isActive
                  ? _WorkoutCard(
                    title: workout.title,
                    clock: workout.clock,
                    rest: rest,
                    restIsOver: _restIsOver,
                    onOpen: _open,
                    onDiscard: _discard,
                  )
                  : const SizedBox.shrink(),
        ),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({
    required this.title,
    required this.clock,
    required this.rest,
    required this.restIsOver,
    required this.onOpen,
    required this.onDiscard,
  });

  final String title;
  final SessionClock clock;
  final RestTimerState? rest;
  final bool restIsOver;
  final VoidCallback onOpen;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    bottom: false,
    minimum: const EdgeInsets.symmetric(horizontal: Gap.m),
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: Gap.s),
      decoration: BoxDecoration(
        // The border separates the card from dark pages, where no shadow shows.
        border: Border.all(color: AppTokens.dark.outline),
        borderRadius: BorderRadius.circular(Radii.l),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.l - 1),
        child: InkBlock(builder: _content),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final tokens = context.tokens;
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if (d.velocity.pixelsPerSecond.dy < -200) onOpen();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 3,
            width: double.infinity,
            child: AnimatedSwitcher(
              duration: context.motion(200),
              child: switch (rest) {
                final rest? => RestProgress(
                  endsAt: rest.endsAt,
                  totalSeconds: rest.totalSeconds,
                ),
                null => SizedBox.expand(
                  child: ColoredBox(color: tokens.accent),
                ),
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  hint: 'Resume workout',
                  child: InkWell(
                    onTap: onOpen,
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
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.textStyles.bodySmall?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: context.motion(200),
                                  layoutBuilder:
                                      (current, previous) => Stack(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        children: [
                                          ...previous,
                                          if (current != null) current,
                                        ],
                                      ),
                                  child: _status(context),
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
                onPressed: onDiscard,
              ),
              const SizedBox(width: Gap.xs),
            ],
          ),
        ],
      ),
    );
  }

  /// One line of the same style in each state, so the card keeps its height.
  /// The keys start a cross-fade only when the state changes.
  Widget _status(BuildContext context) {
    final style = context.textStyles.titleSmall;
    if (rest case final rest?) {
      return SecondTicker(
        key: const ValueKey('rest'),
        anchor: rest.endsAt,
        builder:
            (_, now) => Text(
              'Rest ${formatDuration(remainingSeconds(rest.endsAt, now))}',
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      );
    }
    if (restIsOver) {
      return Text(
        'Rest is over',
        key: const ValueKey('over'),
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return ElapsedText(
      clock,
      key: const ValueKey('elapsed'),
      style: style?.copyWith(
        color: clock.isRunning ? null : context.tokens.textMuted,
      ),
    );
  }
}
