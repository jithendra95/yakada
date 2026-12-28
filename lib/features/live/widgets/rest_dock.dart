import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/rest_timer_controller.dart';
import 'second_ticker.dart';

/// The running rest timer at the bottom of the logger.
class RestDock extends ConsumerStatefulWidget {
  const RestDock({super.key});

  @override
  ConsumerState<RestDock> createState() => _RestDockState();
}

class _RestDockState extends ConsumerState<RestDock> {
  /// Keeps the content on screen while the dock slides out.
  RestTimerState? _last;

  @override
  Widget build(BuildContext context) {
    final timer = _last = ref.watch(restTimerProvider) ?? _last;
    if (timer == null) return const SizedBox(width: double.infinity);
    final controller = ref.read(restTimerProvider.notifier);
    Widget step(BuildContext context, String label, String hint, int seconds) =>
        Semantics(
          label: hint,
          button: true,
          excludeSemantics: true,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.tokens.outline,
              foregroundColor: context.tokens.text,
              minimumSize: const Size(52, 40),
              padding: const EdgeInsets.symmetric(horizontal: Gap.s),
            ),
            onPressed: () {
              Haptics.selection();
              controller.adjust(seconds);
            },
            child: Text(label),
          ),
        );
    return InkBlock(
      builder:
          (context) => SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RestProgress(
                  endsAt: timer.endsAt,
                  totalSeconds: timer.totalSeconds,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.l,
                    Gap.xs,
                    Gap.m,
                    Gap.xs,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          label: 'Rest time left',
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: RemainingText(
                              timer.endsAt,
                              style: context.textStyles.headlineLarge,
                            ),
                          ),
                        ),
                      ),
                      step(context, '−15', 'Remove 15 seconds', -15),
                      const SizedBox(width: Gap.s),
                      step(context, '+15', 'Add 15 seconds', 15),
                      const SizedBox(width: Gap.s),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: context.tokens.ink,
                          foregroundColor: context.tokens.onInk,
                          padding: const EdgeInsets.symmetric(
                            horizontal: Gap.l,
                          ),
                        ),
                        onPressed: () {
                          Haptics.selection();
                          controller.skip();
                        },
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

/// A line that shrinks to zero. It moves once per second, so it costs no
/// frames in between.
class RestProgress extends StatelessWidget {
  const RestProgress({
    super.key,
    required this.endsAt,
    required this.totalSeconds,
  });

  final DateTime endsAt;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SecondTicker(
      anchor: endsAt,
      builder:
          (context, now) => TweenAnimationBuilder<double>(
            tween: Tween(
              end:
                  totalSeconds <= 0
                      ? 0
                      : (remainingSeconds(endsAt, now) / totalSeconds).clamp(
                        0,
                        1,
                      ),
            ),
            duration: context.motion(250),
            builder:
                (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 3,
                  color: context.tokens.accent,
                  backgroundColor: context.tokens.outline,
                ),
          ),
    ),
  );
}
