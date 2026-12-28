import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/workout_draft.dart';
import '../widgets/draft_exercise_card.dart';
import '../widgets/reorder_sheet.dart';
import '../widgets/superset_label.dart';
import '../widgets/workout_not_found.dart';

/// Edits a copy in memory. Nothing changes until the user saves.
class WorkoutEditScreen extends ConsumerStatefulWidget {
  const WorkoutEditScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  ConsumerState<WorkoutEditScreen> createState() => _WorkoutEditScreenState();
}

class _WorkoutEditScreenState extends ConsumerState<WorkoutEditScreen> {
  WorkoutDraft? _draft;
  bool _isLoading = true;
  bool _hasFailed = false;
  bool _isSaving = false;
  final _rowKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detail = await ref
          .read(workoutRepositoryProvider)
          .getDetail(widget.workoutId);
      if (!mounted) return;
      setState(() {
        _draft = detail == null ? null : WorkoutDraft(detail);
        _isLoading = false;
        _hasFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasFailed = true;
        });
      }
    }
  }

  void _message(String text, {SnackBarAction? action}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), action: action));

  Future<void> _save() async {
    final draft = _draft!;
    FocusScope.of(context).unfocus();
    final problem = draft.validate(now: ref.read(clockProvider)());
    if (problem != null) {
      _message(switch (problem.error) {
        DraftError.noSets => 'Add at least one set.',
        DraftError.startInFuture => 'The start cannot be in the future.',
        DraftError.invalidSet => switch (problem.field!) {
          SetField.weight => 'Enter the weight of this set.',
          SetField.reps => 'Enter at least 1 rep.',
          SetField.duration => 'Enter a time above zero.',
          SetField.distance => 'Enter a distance above zero.',
        },
      });
      final row = _rowKeys[problem.setId]?.currentContext;
      if (row != null) {
        await Scrollable.ensureVisible(
          row,
          alignment: 0.3,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref.read(workoutRepositoryProvider).saveEdited(draft.toDetail());
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _message('Could not save the workout. Try again.');
    }
  }

  Future<void> _confirmLeave() async {
    final leave = await confirmDialog(
      context,
      title: 'Discard your changes?',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      isDestructive: true,
    );
    if (leave && mounted) Navigator.of(context).pop(false);
  }

  Future<void> _pickStart() async {
    final draft = _draft!;
    final now = ref.read(clockProvider)();
    final start = draft.workout.startedAt;
    final date = await showDatePicker(
      context: context,
      initialDate: start.isAfter(now) ? now : start,
      firstDate: DateTime(1990),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null) return;
    draft.setStart(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  Future<void> _pickDuration() async {
    final seconds = await showDurationPicker(
      context,
      initialSeconds: _draft!.workout.durationS,
      showHours: true,
    );
    if (seconds != null) _draft!.setDuration(seconds);
  }

  Future<List<Exercise>> _pick({bool single = false}) async {
    final ids = await pickExercises(context, single: single);
    if (ids == null || ids.isEmpty) return const [];
    return ref.read(exerciseRepositoryProvider).getByIds(ids);
  }

  Future<void> _addExercises() async {
    final picked = await _pick();
    if (mounted && picked.isNotEmpty) _draft!.addExercises(picked);
  }

  Future<void> _exerciseMenu(WorkoutExercise item) async {
    final draft = _draft!;
    final index = draft.exercises.indexWhere((e) => e.id == item.id);
    final previous = index > 0 ? draft.exercises[index - 1] : null;
    final canJoin =
        previous != null &&
        (item.supersetGroup == null ||
            item.supersetGroup != previous.supersetGroup);
    final action = await showActionSheet<_ExerciseAction>(
      context,
      title: item.exercise.name,
      actions: [
        if (draft.exercises.length > 1)
          const SheetAction(
            value: _ExerciseAction.reorder,
            label: 'Reorder exercises',
            icon: Icons.swap_vert,
          ),
        const SheetAction(
          value: _ExerciseAction.replace,
          label: 'Replace exercise',
          icon: Icons.find_replace,
        ),
        if (canJoin)
          const SheetAction(
            value: _ExerciseAction.join,
            label: 'Superset with the exercise above',
            icon: Icons.link,
          ),
        if (item.supersetGroup != null)
          const SheetAction(
            value: _ExerciseAction.leave,
            label: 'Remove from superset',
            icon: Icons.link_off,
          ),
        const SheetAction(
          value: _ExerciseAction.remove,
          label: 'Remove exercise',
          icon: Icons.delete_outline,
          isDestructive: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _ExerciseAction.reorder:
        final ids = await showReorderSheet(context, draft.exercises);
        if (ids != null && mounted) draft.reorder(ids);
      case _ExerciseAction.replace:
        final picked = await _pick(single: true);
        if (mounted && picked.isNotEmpty) {
          draft.replaceExercise(item.id, picked.first);
        }
      case _ExerciseAction.join:
        draft.joinPrevious(item.id);
      case _ExerciseAction.leave:
        draft.leaveSuperset(item.id);
      case _ExerciseAction.remove:
        final confirmed =
            item.sets.isEmpty ||
            await confirmDialog(
              context,
              title: 'Remove ${item.exercise.name}?',
              message: 'This also removes its sets.',
              confirmLabel: 'Remove',
              isDestructive: true,
            );
        if (confirmed && mounted) draft.removeExercise(item.id);
    }
  }

  void _removeSet(String setId) {
    final undo = _draft!.removeSet(setId);
    _message(
      'Set deleted',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          if (mounted) undo();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit workout')),
        body:
            _isLoading
                ? const SizedBox.shrink()
                : _hasFailed
                ? ErrorRetry(onRetry: _load)
                : const WorkoutNotFound(),
      );
    }
    return ListenableBuilder(
      listenable: draft,
      builder:
          (context, _) => PopScope(
            canPop: !draft.isDirty || _isSaving,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _confirmLeave();
            },
            child: Scaffold(
              appBar: AppBar(
                title: const Text('Edit workout'),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: Gap.s),
                    child: TextButton(
                      onPressed: _isSaving ? null : _save,
                      child: Text(_isSaving ? 'Saving…' : 'Save'),
                    ),
                  ),
                ],
              ),
              body: _form(draft),
            ),
          ),
    );
  }

  Widget _form(WorkoutDraft draft) {
    final format = ref.watch(formattersProvider);
    final workout = draft.workout;
    final supersets = supersetNumbers(draft.exercises);
    // Not lazy: a save must be able to scroll to any set with a problem.
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(
            child: Column(
              children: [
                TextFormField(
                  initialValue: workout.title,
                  style: context.textStyles.titleMedium,
                  onChanged: draft.setTitle,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: Gap.m),
                TextFormField(
                  initialValue: workout.notes,
                  onChanged: draft.setNotes,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: Column(
              children: [
                _HeaderTile(
                  icon: Icons.event,
                  label: 'Start',
                  value: format.dateTime(workout.startedAt),
                  onTap: _pickStart,
                ),
                _HeaderTile(
                  icon: Icons.schedule,
                  label: 'Duration',
                  value: format.durationLong(workout.durationS),
                  onTap: _pickDuration,
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          for (final item in draft.exercises)
            Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: DraftExerciseCard(
                draft: draft,
                item: item,
                superset: supersets[item.supersetGroup],
                rowKeyOf: (id) => _rowKeys.putIfAbsent(id, GlobalKey.new),
                onMenu: () => _exerciseMenu(item),
                onRemoveSet: _removeSet,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(Gap.l),
            child: PrimaryButton(
              tone: ButtonTone.ink,
              onPressed: _addExercises,
              icon: Icons.add,
              label: 'Add exercise',
            ),
          ),
        ],
      ),
    );
  }
}

enum _ExerciseAction { reorder, replace, join, leave, remove }

class _HeaderTile extends StatelessWidget {
  const _HeaderTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.tokens.textMuted),
          const SizedBox(width: Gap.m),
          Text(label, style: context.textStyles.bodyLarge),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: context.textStyles.titleSmall,
            ),
          ),
        ],
      ),
    ),
  );
}
