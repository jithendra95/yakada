import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/haptics.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/widgets/rest_choice.dart';
import '../../exercises/widgets/set_lines.dart';
import '../application/routine_draft.dart';
import 'reorder_sheet.dart';
import 'superset_sheet.dart';

enum _Action { reorder, replace, superset, leaveSuperset, remove }

/// One exercise in the routine editor: note, rest, and target sets.
class EditorExerciseCard extends ConsumerWidget {
  const EditorExerciseCard({
    super.key,
    required this.draft,
    required this.item,
    required this.supersetLetter,
  });

  final RoutineDraft draft;
  final RoutineExercise item;
  final String? supersetLetter;

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final many = draft.exercises.length > 1;
    final action = await showActionSheet<_Action>(
      context,
      title: item.exercise.name,
      actions: [
        if (many)
          const SheetAction(
            value: _Action.reorder,
            label: 'Reorder exercises',
            icon: Icons.swap_vert,
          ),
        const SheetAction(
          value: _Action.replace,
          label: 'Replace exercise',
          icon: Icons.sync,
        ),
        if (many)
          SheetAction(
            value: _Action.superset,
            label: item.supersetGroup == null ? 'Superset' : 'Edit superset',
            icon: Icons.link,
          ),
        if (item.supersetGroup != null)
          const SheetAction(
            value: _Action.leaveSuperset,
            label: 'Remove from superset',
            icon: Icons.link_off,
          ),
        const SheetAction(
          value: _Action.remove,
          label: 'Remove exercise',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _Action.reorder:
        final order = await showReorderSheet(
          context,
          title: 'Reorder exercises',
          items: draft.exercises,
          labelOf: (e) => e.exercise.name,
          leadingOf: (e) => ExerciseThumbnail(e.exercise, size: 36),
        );
        if (order != null) draft.setOrder([for (final e in order) e.id]);
      case _Action.replace:
        final repository = ref.read(exerciseRepositoryProvider);
        final sessions = ref.read(activeWorkoutRepositoryProvider);
        final ids = await pickExercises(context, single: true);
        if (ids == null || ids.isEmpty) return;
        final exercise = await repository.getById(ids.single);
        if (exercise == null) return;
        final lastSessions = await loadLastSessions(sessions, ids);
        draft.replaceExercise(
          item.id,
          exercise,
          lastSession: lastSessions[exercise.id],
        );
      case _Action.superset:
        final ids = await showSupersetSheet(
          context,
          all: draft.exercises,
          current: item,
        );
        if (ids != null) draft.groupSuperset(ids);
      case _Action.leaveSuperset:
        draft.leaveSuperset(item.id);
      case _Action.remove:
        draft.removeExercise(item.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final int fallback =
        item.exercise.restSeconds ??
        ref.watch(settingsProvider.select((s) => s.defaultRestSeconds));
    final type = item.exercise.type;
    final isRange = draft.usesRepRange(item.id);
    final marks = setMarks(item.sets.map((s) => s.type));
    return SupersetFrame(
      group: item.supersetGroup,
      child: Panel(
        padding: const EdgeInsets.symmetric(vertical: Gap.s),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap:
                        () => context.push(Routes.exercise(item.exercise.id)),
                    child: Padding(
                      padding: const EdgeInsets.only(left: Gap.l),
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
                                  style: context.textStyles.titleMedium,
                                ),
                                if (supersetLetter != null)
                                  Text(
                                    'Superset $supersetLetter',
                                    style: context.textStyles.labelMedium
                                        ?.copyWith(
                                          color: t.supersetColor(
                                            item.supersetGroup!,
                                          ),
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
                  tooltip: 'Options for ${item.exercise.name}',
                  color: t.textMuted,
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _openMenu(context, ref),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.l),
              child: TextFormField(
                initialValue: item.notes,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                style: context.textStyles.bodyMedium,
                onChanged: (v) => draft.setNote(item.id, v),
                decoration: const InputDecoration(
                  hintText: 'Add a note for each session',
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: Gap.s),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.s),
              // Wraps when large text does not fit on one line.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  _InlineButton(
                    icon: Icons.timer_outlined,
                    label: _restText(item.restSeconds, fallback),
                    onPressed: () async {
                      FocusManager.instance.primaryFocus?.unfocus();
                      final choice = await showRestChoice(
                        context,
                        current: item.restSeconds,
                        fallback: fallback,
                      );
                      if (choice != null) {
                        draft.setRest(item.id, choice.seconds);
                      }
                    },
                  ),
                  if (type.hasReps)
                    _InlineButton(
                      icon:
                          isRange
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                      label: 'Rep range',
                      isChecked: isRange,
                      onPressed: () {
                        Haptics.selection();
                        draft.setRepRange(item.id, !isRange);
                      },
                    ),
                ],
              ),
            ),
            SetGridHeader(type: type),
            for (final (i, set) in item.sets.indexed)
              _SetRow(
                key: ValueKey(set.id),
                draft: draft,
                item: item,
                set: set,
                mark: marks[i],
                isRange: isRange,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.l, Gap.s),
              child: PrimaryButton(
                tone: ButtonTone.quiet,
                onPressed: () {
                  Haptics.selection();
                  draft.addSet(item.id);
                },
                icon: Icons.add,
                label: 'Add set',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _restText(int? seconds, int fallback) {
  final value = seconds ?? fallback;
  final text = value == 0 ? 'Rest off' : 'Rest ${formatDuration(value)}';
  return seconds == null ? '$text (default)' : text;
}

class _InlineButton extends StatelessWidget {
  const _InlineButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isChecked,
  });

  final IconData icon;
  final String label;
  final bool? isChecked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: isChecked,
    child: TextButton.icon(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: Gap.s),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    ),
  );
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    super.key,
    required this.draft,
    required this.item,
    required this.set,
    required this.mark,
    required this.isRange,
  });

  final RoutineDraft draft;
  final RoutineExercise item;
  final RoutineSet set;
  final String mark;
  final bool isRange;

  void _delete(BuildContext context) {
    final undo = draft.removeSet(item.id, set.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Set deleted.'),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(label: 'Undo', onPressed: undo),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final canDelete = item.sets.length > 1;
    final targets = set.targets;
    Widget reps(int? value, ValueChanged<num?> onChanged) => MetricInputField(
      field: SetField.reps,
      placeholder: null,
      canonicalValue: value,
      onChanged: onChanged,
    );
    return Dismissible(
      key: ValueKey(set.id),
      direction:
          canDelete ? DismissDirection.endToStart : DismissDirection.none,
      onDismissed: (_) => _delete(context),
      background: const DeleteBackground(),
      child: SetGrid(
        type: item.exercise.type,
        badge: SetTypeBadge(
          type: set.type,
          number: int.tryParse(mark),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final choice = await showSetTypeSheet(
              context,
              current: set.type,
              canDelete: canDelete,
            );
            if (choice == null || !context.mounted) return;
            if (choice.delete) _delete(context);
            if (choice.type case final type?) {
              draft.setType(item.id, set.id, type);
            }
          },
        ),
        fields: [
          for (final field in item.exercise.type.fields)
            if (field == SetField.reps && isRange)
              Row(
                children: [
                  Expanded(
                    child: reps(
                      targets.repsMin,
                      (v) => draft.setRepBound(
                        item.id,
                        set.id,
                        v?.toInt(),
                        max: false,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Text('–', style: TextStyle(color: t.textMuted)),
                  ),
                  Expanded(
                    child: reps(
                      targets.repsMax,
                      (v) => draft.setRepBound(
                        item.id,
                        set.id,
                        v?.toInt(),
                        max: true,
                      ),
                    ),
                  ),
                ],
              )
            else
              MetricInputField(
                field: field,
                placeholder: null,
                canonicalValue: targets.asValues[field],
                shortDistance:
                    item.exercise.type == ExerciseType.weightDistance,
                onChanged: (v) => draft.setValue(item.id, set.id, field, v),
              ),
        ],
      ),
    );
  }
}
