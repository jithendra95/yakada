import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/live_state.dart';
import '../application/live_workout_controller.dart';
import '../sheets/note_sheet.dart';
import '../sheets/reorder_sheet.dart';
import '../sheets/superset_sheet.dart';
import '../sheets/warmup_sheet.dart';
import 'item_motion.dart';
import 'set_row.dart';

/// One exercise with its sets. Rebuilds for header changes and when sets come
/// or go, not for values.
class ExerciseCard extends ConsumerWidget {
  const ExerciseCard({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = ref.watch(liveExerciseProvider(exerciseId));
    if (item == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    final exercise = item.exercise;
    final label = ref.watch(
      liveWorkoutProvider.select(
        (s) => s.valueOrNull?.supersetLabel(exerciseId),
      ),
    );
    final showRpe =
        ref.watch(settingsProvider.select((s) => s.rpeEnabled)) &&
        exercise.type.allowsRpe;
    final group = item.supersetGroup;
    final groupColor = group == null ? null : tokens.supersetColor(group);

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Material(
        color: tokens.surface,
        child: SupersetFrame(
          group: group,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                item: item,
                supersetLabel: label,
                supersetColor: groupColor,
              ),
              _MetaRow(item: item),
              if (hasStopwatchColumn(
                exercise.type,
                isEnabled: ref.watch(
                  settingsProvider.select((s) => s.inlineStopwatch),
                ),
              ))
                _StopwatchGridHeader(type: exercise.type)
              else
                SetGridHeader(
                  type: exercise.type,
                  showPrevious: true,
                  showRpe: showRpe,
                  showCheck: true,
                ),
              _SetRows(item: item),
              _AddSetButton(exerciseId: exerciseId),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rows. A new set grows in, and a removed one closes its gap.
class _SetRows extends StatefulWidget {
  const _SetRows({required this.item});

  final LiveExercise item;

  @override
  State<_SetRows> createState() => _SetRowsState();
}

class _SetRowsState extends State<_SetRows> {
  final _motion = ItemMotion();

  @override
  Widget build(BuildContext context) {
    final entries = _motion.update(
      widget.item.setIds,
      isEnabled: context.motion(Motion.resize) > Duration.zero,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (:id, :gap) in entries)
          if (gap != null)
            ClosingGap(gap)
          else
            Reveal(
              key: _motion.keyOf(id),
              appear: _motion.isEntering(id),
              child: SetRow(
                setId: id,
                exerciseId: widget.item.id,
                exercise: widget.item.exercise,
              ),
            ),
      ],
    );
  }
}

/// [SetGridHeader] with an empty title above the stopwatch column.
class _StopwatchGridHeader extends ConsumerWidget {
  const _StopwatchGridHeader({required this.type});

  final ExerciseType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final format = ref.watch(formattersProvider);
    final muted = context.tokens.textMuted;
    Widget title(String text) => Text(
      text,
      maxLines: 1,
      textAlign: TextAlign.center,
      style: context.textStyles.labelSmall?.copyWith(color: muted),
    );
    return SetGrid(
      type: type,
      minHeight: 28,
      badge: title('SET'),
      previous: title('PREVIOUS'),
      rpe: const SizedBox.shrink(),
      check: Icon(Icons.check, size: 16, color: muted),
      fields: [
        for (final field in type.fields)
          title(switch (field) {
            SetField.weight => format.weightUnit.label.toUpperCase(),
            SetField.distance => format.distanceLabel().toUpperCase(),
            SetField.duration => 'TIME',
            SetField.reps => 'REPS',
          }),
      ],
    );
  }
}

enum _MenuAction { reorder, replace, superset, leaveSuperset, warmup, remove }

class _Header extends ConsumerWidget {
  const _Header({
    required this.item,
    required this.supersetLabel,
    required this.supersetColor,
  });

  final LiveExercise item;
  final String? supersetLabel;
  final Color? supersetColor;

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    Haptics.selection();
    final live = ref.read(liveWorkoutProvider).valueOrNull;
    if (live == null) return;
    final hasOthers = live.exerciseOrder.length > 1;
    final action = await showActionSheet<_MenuAction>(
      context,
      title: item.exercise.name,
      actions: [
        if (hasOthers)
          const SheetAction(
            value: _MenuAction.reorder,
            label: 'Reorder exercises',
            icon: Icons.swap_vert,
          ),
        const SheetAction(
          value: _MenuAction.replace,
          label: 'Replace exercise',
          icon: Icons.sync_alt,
        ),
        if (hasOthers)
          const SheetAction(
            value: _MenuAction.superset,
            label: 'Add to superset',
            icon: Icons.link,
          ),
        if (item.supersetGroup != null)
          const SheetAction(
            value: _MenuAction.leaveSuperset,
            label: 'Remove from superset',
            icon: Icons.link_off,
          ),
        if (item.exercise.type == ExerciseType.weightReps)
          const SheetAction(
            value: _MenuAction.warmup,
            label: 'Add warm-up sets',
            icon: Icons.local_fire_department_outlined,
          ),
        const SheetAction(
          value: _MenuAction.remove,
          label: 'Remove exercise',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    final controller = ref.read(liveWorkoutProvider.notifier);
    switch (action) {
      case _MenuAction.reorder:
        await showReorderSheet(context);
      case _MenuAction.replace:
        final picked = await pickExercises(context, single: true);
        if (picked != null && picked.isNotEmpty) {
          await controller.replaceExercise(item.id, picked.first);
        }
      case _MenuAction.superset:
        final partner = await showSupersetSheet(context, item.id);
        if (partner != null) controller.groupSuperset(item.id, partner);
      case _MenuAction.leaveSuperset:
        controller.leaveSuperset(item.id);
      case _MenuAction.warmup:
        final steps = await showWarmupSheet(context, item.id);
        if (steps != null) controller.insertWarmups(item.id, steps);
      case _MenuAction.remove:
        final current = ref.read(liveWorkoutProvider).valueOrNull;
        final hasDone =
            current?.setsOf(item.id).any((s) => s.isCompleted) ?? false;
        if (hasDone &&
            !await confirmDialog(
              context,
              title: 'Remove ${item.exercise.name}?',
              message: 'This also deletes its completed sets.',
              confirmLabel: 'Remove',
              isDestructive: true,
            )) {
          return;
        }
        controller.removeExercise(item.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => context.push(Routes.exercise(item.exercise.id)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, 0, Gap.xs),
              child: Row(
                children: [
                  ExerciseThumbnail(item.exercise, size: 40),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.exercise.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textStyles.titleMedium,
                        ),
                        if (supersetLabel != null)
                          Text(
                            'Superset $supersetLabel',
                            style: context.textStyles.labelMedium?.copyWith(
                              color: supersetColor,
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
        IconButton(
          tooltip: 'Exercise options',
          icon: const Icon(Icons.more_vert),
          onPressed: () => _openMenu(context, ref),
        ),
      ],
    );
  }
}

/// Rest time and notes.
class _MetaRow extends ConsumerWidget {
  const _MetaRow({required this.item});

  final LiveExercise item;

  Future<void> _editRest(BuildContext context, WidgetRef ref, int now) async {
    Haptics.selection();
    final controller = ref.read(liveWorkoutProvider.notifier);
    final seconds = await showDurationPicker(
      context,
      title: 'Rest time',
      initialSeconds: now == 0 ? 90 : now,
      allowOff: true,
      secondInterval: 5,
    );
    if (seconds == null) return;
    await controller.setRest(item.id, seconds);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = ref.watch(
      settingsProvider.select((s) => s.defaultRestSeconds),
    );
    final rest = resolveRest(
      workoutExercise: item.restSeconds,
      exercise: item.exercise.restSeconds,
      fallback: fallback,
    );
    final pinned = item.exercise.pinnedNote;
    void editNote() => unawaited(showNoteSheet(context, item.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pinned != null)
          _Note(icon: Icons.push_pin, text: pinned, onTap: editNote),
        if (item.notes case final note?)
          _Note(icon: Icons.notes, text: note, onTap: editNote),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.s),
          child: Row(
            children: [
              _MetaButton(
                icon:
                    rest == 0 ? Icons.timer_off_outlined : Icons.timer_outlined,
                label: rest == 0 ? 'Rest off' : 'Rest ${formatDuration(rest)}',
                isActive: rest > 0,
                onTap: () => _editRest(context, ref, rest),
              ),
              if (pinned == null && item.notes == null)
                _MetaButton(
                  icon: Icons.edit_note,
                  label: 'Add note',
                  onTap: editNote,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetaButton extends StatelessWidget {
  const _MetaButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = isActive ? tokens.text : tokens.textMuted;
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color,
        iconColor: tokens.textMuted,
        padding: const EdgeInsets.symmetric(horizontal: Gap.s),
        minimumSize: const Size(0, minTouchTarget),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: context.textStyles.labelLarge,
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text, required this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: context.tokens.textMuted),
          ),
          const SizedBox(width: Gap.s),
          Expanded(
            child: Text(
              text,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: context.textStyles.bodyMedium,
            ),
          ),
        ],
      ),
    ),
  );
}

class _AddSetButton extends ConsumerWidget {
  const _AddSetButton({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.l, Gap.s),
    child: PrimaryButton(
      label: 'Add set',
      icon: Icons.add,
      tone: ButtonTone.quiet,
      onPressed: () {
        Haptics.selection();
        ref.read(liveWorkoutProvider.notifier).addSet(exerciseId);
      },
    ),
  );
}
