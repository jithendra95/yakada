import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_events.dart';
import '../application/live_workout_controller.dart';
import '../application/stopwatch_controller.dart';
import 'live_scope.dart';
import 'second_ticker.dart';

/// Types with two inputs leave no room for a button inside the time field, so
/// the stopwatch gets a column. These types have no RPE column.
bool hasStopwatchColumn(ExerciseType type, {required bool isEnabled}) =>
    isEnabled &&
    type.fields.length > 1 &&
    type.fields.contains(SetField.duration);

/// One set. Watches everything except the typed values, so a keystroke rebuilds
/// only its own input.
class SetRow extends ConsumerStatefulWidget {
  const SetRow({
    super.key,
    required this.setId,
    required this.exerciseId,
    required this.exercise,
  });

  final String setId;
  final String exerciseId;
  final Exercise exercise;

  /// Tests count row builds with it.
  @visibleForTesting
  static void Function(String setId)? debugOnBuild;

  @override
  ConsumerState<SetRow> createState() => _SetRowState();
}

class _SetRowState extends ConsumerState<SetRow> {
  SetField? _invalid;

  LiveWorkoutController get _controller =>
      ref.read(liveWorkoutProvider.notifier);

  void _toggle() {
    final scope = LiveScope.of(context);
    final result = _controller.toggleComplete(widget.setId);
    switch (result.status) {
      case ToggleStatus.ignored:
        return;
      case ToggleStatus.reopened:
        Haptics.selection();
        setState(() => _invalid = null);
      case ToggleStatus.invalid:
        Haptics.error();
        final field = result.invalidField!;
        setState(() => _invalid = field);
        scope.inputs.focus((setId: widget.setId, field: field));
        SemanticsService.announce(switch (field) {
          SetField.weight => 'Enter a weight',
          SetField.reps => 'Enter at least one rep',
          SetField.duration => 'Enter a time',
          SetField.distance => 'Enter a distance',
        }, Directionality.of(context));
      case ToggleStatus.completed:
        setState(() => _invalid = null);
        if (scope.inputs.focused?.setId == widget.setId) {
          FocusManager.instance.primaryFocus?.unfocus();
        }
        _celebrate(result.records);
        _scrollToPartner(scope);
    }
  }

  void _celebrate(List<RecordHit> records) {
    if (records.isEmpty || !ref.read(settingsProvider).liveRecordBanner) {
      Haptics.success();
      return;
    }
    Haptics.celebrate();
    ref.read(liveEventProvider.notifier).state = RecordEvent(
      exerciseName: widget.exercise.name,
      hits: records,
    );
  }

  void _scrollToPartner(LiveScope scope) {
    if (!ref.read(settingsProvider).smartSupersetScroll) return;
    final live = ref.read(liveWorkoutProvider).valueOrNull;
    if (live == null) return;
    final next = nextSupersetExercise(live.items, widget.exerciseId);
    if (next != null) unawaited(scope.scrollToExercise(next));
  }

  Future<void> _chooseType(SetType current) async {
    Haptics.selection();
    final controller = _controller;
    final choice = await showSetTypeSheet(context, current: current);
    if (choice == null) return;
    if (choice.delete) {
      if (mounted) _remove();
    } else if (choice.type case final type?) {
      controller.setType(widget.setId, type);
    }
  }

  Future<void> _chooseRpe(double? current) async {
    Haptics.selection();
    final controller = _controller;
    final choice = await showRpeSheet(context, current: current);
    if (choice != null) controller.setRpe(widget.setId, choice.rpe);
  }

  void _remove() {
    final controller = _controller;
    final messenger = ScaffoldMessenger.of(context);
    final removed = controller.removeSet(widget.setId);
    if (removed == null) return;
    Haptics.selection();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Set deleted'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => controller.undoRemoveSet(removed),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      SetRow.debugOnBuild?.call(widget.setId);
      return true;
    }());
    final view = ref.watch(liveSetProvider(widget.setId));
    if (view == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    final type = widget.exercise.type;
    final showRpe =
        ref.watch(settingsProvider.select((s) => s.rpeEnabled)) &&
        type.allowsRpe;
    final showStopwatch = ref.watch(
      settingsProvider.select((s) => s.inlineStopwatch),
    );

    return Dismissible(
      key: ValueKey(widget.setId),
      direction: DismissDirection.endToStart,
      dismissThresholds: const {DismissDirection.endToStart: 0.35},
      onUpdate: (d) {
        if (d.reached != d.previousReached) Haptics.selection();
      },
      onDismissed: (_) => _remove(),
      background: const DeleteBackground(),
      child: AnimatedContainer(
        duration: context.motion(220),
        curve: Curves.easeOut,
        color: view.isCompleted ? tokens.setComplete : tokens.surface,
        child: SetGrid(
          type: type,
          badge: SetTypeBadge(
            type: view.type,
            number: view.number,
            onTap: () => _chooseType(view.type),
          ),
          previous: _PreviousCell(
            text: switch (view.previous) {
              null => null,
              final values => ref
                  .watch(formattersProvider)
                  .setLine(type, values),
            },
            medals: view.medals,
            onTap: () {
              Haptics.selection();
              setState(() => _invalid = null);
              _controller.copyPrevious(widget.setId);
            },
          ),
          fields: [
            for (final field in type.fields)
              _SetInput(
                key: ValueKey(field),
                setId: widget.setId,
                field: field,
                shortDistance: type == ExerciseType.weightDistance,
                hasError: _invalid == field,
                isCompleted: view.isCompleted,
                hasOwnColumn: type.fields.length > 1,
                onEdited: () {
                  if (_invalid != null) setState(() => _invalid = null);
                },
              ),
          ],
          rpe:
              showRpe
                  ? _RpeButton(rpe: view.rpe, onTap: () => _chooseRpe(view.rpe))
                  : hasStopwatchColumn(type, isEnabled: showStopwatch)
                  ? _StopwatchButton(
                    setId: widget.setId,
                    isHidden: view.isCompleted,
                  )
                  : null,
          check: _CheckButton(isChecked: view.isCompleted, onTap: _toggle),
        ),
      ),
    );
  }
}

class _PreviousCell extends StatelessWidget {
  const _PreviousCell({
    required this.text,
    required this.medals,
    required this.onTap,
  });

  final String? text;
  final Set<RecordKind> medals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Flexible(
        child: Semantics(
          button: text != null,
          label:
              text == null
                  ? 'No previous set'
                  : 'Previous: $text. Tap to copy.',
          excludeSemantics: true,
          child: InkWell(
            onTap: text == null ? null : onTap,
            borderRadius: BorderRadius.circular(Radii.s),
            child: SizedBox(
              height: minTouchTarget,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text ?? '–',
                    maxLines: 1,
                    style: context.textStyles.bodySmall?.copyWith(
                      color: context.tokens.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      if (medals.isNotEmpty) RecordMedal(kinds: medals),
    ],
  );
}

class _RpeButton extends StatelessWidget {
  const _RpeButton({required this.rpe, required this.onTap});

  final double? rpe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = rpe == null ? tokens.textMuted : tokens.rpeColor(rpe!);
    return Semantics(
      button: true,
      label: rpe == null ? 'Set RPE' : 'RPE ${formatDecimal(rpe!)}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: minTouchTarget / 2,
        child: SizedBox.square(
          dimension: minTouchTarget,
          child: Center(
            child: Container(
              width: 36,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.s),
                color: tokens.raised,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rpe == null ? 'RPE' : formatDecimal(rpe!),
                  style: (rpe == null
                          ? context.textStyles.labelSmall
                          : context.textStyles.labelLarge)
                      ?.copyWith(color: color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.isChecked, required this.onTap});

  final bool isChecked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      checked: isChecked,
      label: 'Set complete',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: minTouchTarget,
          height: 48,
          child: Center(
            child: TweenAnimationBuilder<double>(
              // Springs once per check.
              key: ValueKey(isChecked),
              tween: Tween(begin: 0.8, end: 1),
              duration: context.motion(260),
              curve: Curves.easeOutBack,
              builder:
                  (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isChecked ? tokens.accent : tokens.raised,
                  borderRadius: BorderRadius.circular(Radii.s),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: isChecked ? tokens.onAccent : tokens.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One value of a set, plus the stopwatch for durations.
class _SetInput extends ConsumerStatefulWidget {
  const _SetInput({
    super.key,
    required this.setId,
    required this.field,
    required this.shortDistance,
    required this.hasError,
    required this.isCompleted,
    required this.hasOwnColumn,
    required this.onEdited,
  });

  final String setId;
  final SetField field;
  final bool shortDistance;
  final bool hasError;
  final bool isCompleted;

  /// The stopwatch button sits in its own column, not in this input.
  final bool hasOwnColumn;
  final VoidCallback onEdited;

  @override
  ConsumerState<_SetInput> createState() => _SetInputState();
}

class _SetInputState extends ConsumerState<_SetInput> {
  final _node = FocusNode();
  LiveInputs? _inputs;

  InputKey get _key => (setId: widget.setId, field: widget.field);

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inputs != null) return;
    _inputs = LiveScope.of(context).inputs..register(_key, _node);
  }

  @override
  void dispose() {
    _inputs?.unregister(_key, _node);
    _node.dispose();
    super.dispose();
  }

  void _onFocus() {
    _inputs?.onFocusChange(_key, _node.hasFocus);
    if (_node.hasFocus) return;
    final controller = ref.read(liveWorkoutProvider.notifier);
    controller.reopenInvalid();
    unawaited(controller.flush());
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(
      liveWorkoutProvider.select(
        (s) => s.valueOrNull?.sets[widget.setId]?.values[widget.field],
      ),
    );
    // Follows the sets above, so only this input rebuilds when they change.
    final (placeholder, placeholderText) = ref.watch(
      liveWorkoutProvider.select((s) {
        final live = s.valueOrNull;
        final hint = live?.placeholderOf(widget.setId);
        final targets = live?.sets[widget.setId]?.targets;
        final isRange =
            widget.field == SetField.reps && (hint?.showsRepRange ?? false);
        return (
          hint?.values[widget.field],
          isRange ? '${targets?.repsMin}–${targets?.repsMax}' : null,
        );
      }),
    );
    final input = MetricInputField(
      field: widget.field,
      canonicalValue: value,
      placeholder: placeholder,
      placeholderText: placeholderText,
      shortDistance: widget.shortDistance,
      focusNode: _node,
      hasError: widget.hasError,
      onChanged: (v) {
        widget.onEdited();
        ref
            .read(liveWorkoutProvider.notifier)
            .setValue(widget.setId, widget.field, v);
      },
      onSubmitted: () => LiveScope.of(context).focusNext(_key),
    );
    final format = ref.watch(formattersProvider);
    String textOf(num? v) => switch (widget.field) {
      _ when v == null => '',
      SetField.weight => format.weight(v.toDouble(), withUnit: false),
      SetField.reps => '$v',
      SetField.duration => formatDuration(v.round()),
      SetField.distance => format.distance(
        v.toDouble(),
        withUnit: false,
        short: widget.shortDistance,
      ),
    };
    final fitted = _FittedInput(
      text:
          value != null
              ? textOf(value)
              : placeholderText ?? textOf(placeholder),
      child: input,
    );
    if (widget.field != SetField.duration) return fitted;
    return _StopwatchInput(
      setId: widget.setId,
      showButton:
          !widget.hasOwnColumn &&
          !widget.isCompleted &&
          ref.watch(settingsProvider.select((s) => s.inlineStopwatch)),
      input: fitted,
    );
  }
}

/// Shrinks the font until [text] fits, so "231.49" stays readable on a narrow
/// phone. It always wraps the input: a change of the tree would close the
/// keyboard.
class _FittedInput extends StatelessWidget {
  const _FittedInput({required this.text, required this.child});

  final String text;
  final Widget child;

  /// Digits are a little narrower than this share of the font size.
  static const _digitWidth = 0.65;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleMedium;
    final full = style?.fontSize ?? 16;
    final scale = MediaQuery.textScalerOf(context).scale(full) / full;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth - 2 * Gap.xs - 2;
        final fits = room / (max(1, text.length) * _digitWidth * scale);
        return Theme(
          data: theme.copyWith(
            textTheme: theme.textTheme.copyWith(
              titleMedium: style?.copyWith(
                fontSize: fits.clamp(min(9.0, full), full).toDouble(),
              ),
            ),
          ),
          child: child,
        );
      },
    );
  }
}

class _StopwatchInput extends ConsumerWidget {
  const _StopwatchInput({
    required this.setId,
    required this.showButton,
    required this.input,
  });

  final String setId;
  final bool showButton;
  final Widget input;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final running = ref.watch(
      stopwatchProvider.select((s) => s?.setId == setId ? s : null),
    );
    return Row(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Keeps the state of the input while the time runs.
              Visibility(
                visible: running == null,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: input,
              ),
              if (running != null)
                SecondTicker(
                  anchor: running.startedAt,
                  builder:
                      (_, now) => Text(
                        formatDuration(
                          running.baseSeconds +
                              now.difference(running.startedAt).inSeconds,
                        ),
                        maxLines: 1,
                        style: context.textStyles.titleMedium?.copyWith(
                          color: tokens.accentText,
                        ),
                      ),
                ),
            ],
          ),
        ),
        if (showButton) _StopwatchButton(setId: setId, width: 32),
      ],
    );
  }
}

class _StopwatchButton extends ConsumerWidget {
  const _StopwatchButton({
    required this.setId,
    this.width = minTouchTarget,
    this.isHidden = false,
  });

  final String setId;
  final double width;
  final bool isHidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isHidden) return const SizedBox.shrink();
    final isRunning = ref.watch(
      stopwatchProvider.select((s) => s?.setId == setId),
    );
    final tokens = context.tokens;
    return Semantics(
      button: true,
      label: isRunning ? 'Stop stopwatch' : 'Start stopwatch',
      excludeSemantics: true,
      child: InkResponse(
        radius: 22,
        onTap: () {
          Haptics.selection();
          FocusManager.instance.primaryFocus?.unfocus();
          final controller = ref.read(liveWorkoutProvider.notifier);
          isRunning
              ? controller.stopStopwatch()
              : controller.startStopwatch(setId);
        },
        child: SizedBox(
          width: width,
          height: minTouchTarget,
          child: Icon(
            isRunning
                ? Icons.stop_circle_rounded
                : Icons.play_circle_outline_rounded,
            size: 24,
            color: isRunning ? tokens.accent : tokens.textMuted,
          ),
        ),
      ),
    );
  }
}
