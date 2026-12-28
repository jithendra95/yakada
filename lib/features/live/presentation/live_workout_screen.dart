import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../shared/shared.dart';
import '../application/live_events.dart';
import '../application/live_workout_controller.dart';
import '../application/rest_timer_controller.dart';
import '../sheets/workout_settings_sheet.dart';
import '../widgets/exercise_card.dart';
import '../widgets/keyboard_bar.dart';
import '../widgets/live_banner.dart';
import '../widgets/live_header.dart';
import '../widgets/live_scope.dart';
import '../widgets/rest_dock.dart';

enum _FinishChoice { finish, back }

/// The workout logger. Watches only the exercise order. Cards, rows, and inputs
/// watch their own data.
class LiveWorkoutScreen extends ConsumerStatefulWidget {
  const LiveWorkoutScreen({super.key});

  @override
  ConsumerState<LiveWorkoutScreen> createState() => _LiveWorkoutScreenState();
}

class _LiveWorkoutScreenState extends ConsumerState<LiveWorkoutScreen> {
  final _inputs = LiveInputs();
  final _scroll = ScrollController();
  final _cardKeys = <String, GlobalKey>{};
  late final Future<void> Function(bool on) _setWakelock;

  @override
  void initState() {
    super.initState();
    _setWakelock = ref.read(wakelockProvider);
    if (ref.read(settingsProvider).keepAwake) unawaited(_setWakelock(true));
    _inputs.addListener(_revealFocused);
  }

  @override
  void dispose() {
    unawaited(_setWakelock(false));
    _inputs.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _minimise() {
    FocusManager.instance.primaryFocus?.unfocus();
    context.canPop() ? context.pop() : context.go(Routes.home);
  }

  /// Scrolls the focused input clear of the bars and the keyboard.
  void _revealFocused() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _inputs.focusedNode?.context?.findRenderObject();
      if (!mounted || box is! RenderBox || !box.attached) return;
      box.showOnScreen(
        rect: Rect.fromLTRB(0, -Gap.l, box.size.width, box.size.height + Gap.l),
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    });
  }

  void _focusNext(InputKey from) {
    final live = ref.read(liveWorkoutProvider).valueOrNull;
    final next = live?.nextInput(from.setId, from.field);
    if (live == null || next == null) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    final isBuilt = _inputs.isBuilt(next);
    _inputs.focus(next);
    if (!isBuilt) unawaited(_scrollToExercise(live.ownerOf[next.setId]!));
  }

  /// The list builds cards lazily, so a far card needs several steps.
  Future<void> _scrollToExercise(String id) async {
    final order = ref.read(liveWorkoutProvider).valueOrNull?.exerciseOrder;
    if (order == null) return;
    for (var step = 0; step < 30 && mounted; step++) {
      final target = _cardKeys[id]?.currentContext;
      if (target != null && target.mounted) {
        return Scrollable.ensureVisible(
          target,
          alignment: 0.05,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
      if (!_scroll.hasClients) return;
      final firstBuilt = order.indexWhere(
        (e) => _cardKeys[e]?.currentContext != null,
      );
      final position = _scroll.position;
      final down = order.indexOf(id) > firstBuilt;
      final offset = (position.pixels +
              position.viewportDimension * (down ? 0.9 : -0.9))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (offset == position.pixels) return;
      await position.animateTo(
        offset,
        duration: const Duration(milliseconds: 90),
        curve: Curves.linear,
      );
    }
  }

  Future<void> _addExercises() async {
    final picked = await pickExercises(context);
    if (picked == null || picked.isEmpty || !mounted) return;
    await ref.read(liveWorkoutProvider.notifier).addExercises(picked);
  }

  Future<void> _finish() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final controller = ref.read(liveWorkoutProvider.notifier);
    controller
      ..stopStopwatch()
      ..reopenInvalid();
    final live = ref.read(liveWorkoutProvider).valueOrNull;
    if (live == null) return;
    if (live.completedSets == 0) {
      final discard = await confirmDialog(
        context,
        title: 'No completed sets',
        message: 'Check at least one set before you finish the workout.',
        cancelLabel: 'Keep training',
        confirmLabel: 'Discard workout',
        isDestructive: true,
      );
      if (discard) await _discard(confirm: false);
      return;
    }
    if (live.openSets > 0) {
      final n = live.openSets;
      final choice = await showActionSheet<_FinishChoice>(
        context,
        title: n == 1 ? '1 set is not checked' : '$n sets are not checked',
        message: 'A finished workout keeps only the checked sets.',
        actions: [
          SheetAction(
            value: _FinishChoice.finish,
            label: n == 1 ? 'Drop it and finish' : 'Drop them and finish',
            icon: Icons.check,
          ),
          const SheetAction(
            value: _FinishChoice.back,
            label: 'Keep training',
            icon: Icons.arrow_back,
          ),
        ],
      );
      if (choice != _FinishChoice.finish) return;
    }
    if (mounted) unawaited(context.push(Routes.finishWorkout));
  }

  Future<void> _discard({bool confirm = true}) async {
    if (confirm &&
        !await confirmDialog(
          context,
          title: 'Discard this workout?',
          message: 'This deletes everything you logged in it.',
          confirmLabel: 'Discard',
          isDestructive: true,
        )) {
      return;
    }
    if (!mounted) return;
    final controller = ref.read(liveWorkoutProvider.notifier);
    _minimise();
    await controller.discard();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      settingsProvider.select((s) => s.keepAwake),
      (_, on) => _setWakelock(on),
    );
    final order = ref.watch(
      liveWorkoutProvider.select((s) => s.valueOrNull?.exerciseOrder),
    );
    if (order == null) return _Placeholder(onClose: _minimise);
    _cardKeys.removeWhere((id, _) => !order.contains(id));

    return LiveScope(
      inputs: _inputs,
      focusNext: _focusNext,
      scrollToExercise: _scrollToExercise,
      child: Scaffold(
        body: Column(
          children: [
            LiveHeader(onMinimise: _minimise, onFinish: _finish),
            const _SaveError(),
            Expanded(
              child: Stack(
                children: [
                  // The keyboard and the bars change the viewport.
                  NotificationListener<ScrollMetricsNotification>(
                    onNotification: (n) {
                      if (n.depth == 0) _onMetrics(n.metrics);
                      return false;
                    },
                    child: CustomScrollView(
                      controller: _scroll,
                      cacheExtent: 600,
                      slivers: [
                        const SliverToBoxAdapter(
                          child: SizedBox(height: Gap.s),
                        ),
                        if (order.isEmpty)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: Gap.xl),
                              child: EmptyState(
                                icon: Icons.fitness_center,
                                title: 'Add your first exercise',
                                message:
                                    'Your sets are saved while you log them.',
                              ),
                            ),
                          ),
                        SliverList.builder(
                          itemCount: order.length,
                          findChildIndexCallback: (key) {
                            final index = order.indexWhere(
                              (id) => _cardKeys[id] == key,
                            );
                            return index < 0 ? null : index;
                          },
                          itemBuilder:
                              (_, index) => ExerciseCard(
                                key: _cardKeys.putIfAbsent(
                                  order[index],
                                  GlobalKey.new,
                                ),
                                exerciseId: order[index],
                              ),
                        ),
                        SliverToBoxAdapter(
                          child: _Footer(
                            onAdd: _addExercises,
                            onDiscard: _discard,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Align(
                    alignment: Alignment.topCenter,
                    child: LiveBanner(),
                  ),
                ],
              ),
            ),
            _BottomBar(inputs: _inputs),
          ],
        ),
      ),
    );
  }

  double? _viewport;

  void _onMetrics(ScrollMetrics metrics) {
    final shrank = _viewport != null && metrics.viewportDimension < _viewport!;
    _viewport = metrics.viewportDimension;
    if (shrank && _inputs.focused != null) _revealFocused();
  }
}

/// The keyboard bar while typing, otherwise the rest timer.
class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.inputs});

  final LiveInputs inputs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isResting = ref.watch(restTimerProvider.select((t) => t != null));
    return ListenableBuilder(
      listenable: inputs,
      builder: (context, _) {
        final focused = inputs.focused;
        if (focused != null) return KeyboardBar(focused: focused);
        final dock =
            isResting
                ? const RestDock()
                : const SizedBox(width: double.infinity);
        final duration = context.motion(200);
        // `AnimatedSize` throws during layout if its duration is zero.
        if (duration == Duration.zero) return dock;
        return AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: dock,
        );
      },
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onAdd, required this.onDiscard});

  final VoidCallback onAdd;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Panel(
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            PrimaryButton(
              label: 'Add exercise',
              icon: Icons.add,
              tone: ButtonTone.ink,
              onPressed: onAdd,
            ),
            const SizedBox(height: Gap.s),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: tokens.raised,
                      foregroundColor: tokens.text,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.s),
                    ),
                    onPressed: () => showWorkoutSettingsSheet(context),
                    child: const Text(
                      'Workout settings',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.s),
                    ),
                    onPressed: onDiscard,
                    child: const Text(
                      'Discard workout',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SaveError extends ConsumerWidget {
  const _SaveError();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(liveSaveFailedProvider)) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.error,
      child: Padding(
        padding: const EdgeInsets.only(left: Gap.l, right: Gap.s),
        child: Row(
          children: [
            Icon(Icons.error, size: 20, color: colors.onError),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Text(
                'Your last changes are not saved.',
                style: context.textStyles.bodyMedium?.copyWith(
                  color: colors.onError,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: colors.onError),
              onPressed: () => ref.read(liveWorkoutProvider.notifier).flush(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown while the workout loads, after an error, and without a workout.
class _Placeholder extends ConsumerWidget {
  const _Placeholder({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveWorkoutProvider);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.keyboard_arrow_down, size: 24),
          onPressed: onClose,
        ),
      ),
      body:
          live.hasError
              ? ErrorRetry(
                message: 'The workout could not be loaded.',
                onRetry: () => ref.invalidate(liveWorkoutProvider),
              )
              : live.isLoading
              ? const SizedBox.shrink()
              // The page slides away after Finish and Discard. The delay stops
              // this text from flashing on the way out.
              : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: const Interval(0.6, 1),
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: const EmptyState(
                  icon: Icons.fitness_center,
                  title: 'No workout in progress',
                  message: 'Start one from the Workout tab.',
                ),
              ),
    );
  }
}
