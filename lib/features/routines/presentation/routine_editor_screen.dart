import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/haptics.dart';
import '../../../core/ids.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/widgets/unsaved_changes_guard.dart';
import '../application/routine_draft.dart';
import '../application/routine_text.dart';
import '../widgets/editor_exercise_card.dart';
import '../widgets/routine_actions.dart';

/// Creates or edits a routine. Pops with its ID after a save.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({
    super.key,
    this.routineId,
    this.folderId,
    this.fromWorkoutId,
  });

  /// Null creates a routine.
  final String? routineId;

  /// Target folder of a new routine.
  final String? folderId;

  /// Prefills a new routine from this workout.
  final String? fromWorkoutId;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  late Future<RoutineDraft?> _load = _loadDraft();
  RoutineDraft? _draft;

  /// Null means the routine or the workout does not exist.
  Future<RoutineDraft?> _loadDraft() async {
    final repository = ref.read(routineRepositoryProvider);
    final sessions = ref.read(activeWorkoutRepositoryProvider);
    RoutineDetail? detail;
    if (widget.routineId case final id?) {
      detail = await repository.getDetail(id);
    } else if (widget.fromWorkoutId case final id?) {
      final workout = await ref.read(workoutRepositoryProvider).getDetail(id);
      detail = workout == null ? null : await repository.draftFromWorkout(id);
    } else {
      detail = RoutineDetail(routine: Routine(id: newId(), name: ''));
    }
    if (detail == null) return null;
    if (widget.folderId case final folderId?) {
      // A stale link can name a deleted folder.
      final folders = await ref.read(foldersProvider.future);
      if (folders.any((f) => f.id == folderId)) {
        detail = detail.copyWith(
          routine: detail.routine.copyWith(folderId: () => folderId),
        );
      }
    }
    final done = await loadLastSessions(
      sessions,
      detail.exercises.map((e) => e.exercise.id),
    );
    final draft = RoutineDraft(detail, done: done.keys);
    if (!mounted) {
      draft.dispose();
      return null;
    }
    return _draft = draft;
  }

  @override
  void dispose() {
    _draft?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load,
    builder: (context, snapshot) {
      if (snapshot.data case final draft?) {
        return _Editor(draft: draft, isNew: widget.routineId == null);
      }
      return Scaffold(
        appBar: AppBar(),
        body: switch (snapshot) {
          AsyncSnapshot(hasError: true) => ErrorRetry(
            onRetry: () => setState(() => _load = _loadDraft()),
          ),
          AsyncSnapshot(connectionState: ConnectionState.done) => EmptyState(
            icon: Icons.search_off,
            title:
                widget.fromWorkoutId == null
                    ? 'Routine not found'
                    : 'Workout not found',
            message: 'It may have been deleted.',
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      );
    },
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.draft, required this.isNew});

  final RoutineDraft draft;
  final bool isNew;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final _name = TextEditingController(text: _draft.routine.name);
  final _nameFocus = FocusNode();
  final _scroll = ScrollController();
  bool _nameMissing = false;
  bool _isSaving = false;

  RoutineDraft get _draft => widget.draft;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _save() async {
    final result = _draft.result;
    if (result.routine.name.isEmpty) {
      Haptics.error();
      setState(() => _nameMissing = true);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _nameFocus.requestFocus();
      return;
    }
    if (result.exercises.isEmpty) {
      Haptics.error();
      _message('Add at least one exercise.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final id = await ref.read(routineRepositoryProvider).save(result);
      if (mounted) {
        // An "Undo" for a set makes no sense after the editor closes.
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        context.pop(id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _message('Could not save the routine.');
    }
  }

  Future<void> _addExercises() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final repository = ref.read(exerciseRepositoryProvider);
    final sessions = ref.read(activeWorkoutRepositoryProvider);
    final ids = await pickExercises(context);
    if (ids == null || ids.isEmpty) return;
    final exercises = await repository.getByIds(ids);
    final lastSessions = await loadLastSessions(sessions, ids);
    if (mounted) _draft.addExercises(exercises, lastSessions: lastSessions);
  }

  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    isDirty: _draft.isDirty,
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(widget.isNew ? 'New routine' : 'Edit routine'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: const Text('Save'),
          ),
          const SizedBox(width: Gap.s),
        ],
      ),
      body: ListenableBuilder(
        listenable: _draft,
        builder: (context, _) {
          final exercises = _draft.exercises;
          final letters = supersetLetters(
            exercises.map((e) => e.supersetGroup),
          );
          return CustomScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(
                    Gap.l,
                    Gap.s,
                    Gap.l,
                    Gap.xs,
                  ),
                  child: _header(),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: Gap.s)),
              SliverList.builder(
                itemCount: exercises.length,
                itemBuilder: (_, i) {
                  // Typed values do not rebuild the list, so read the
                  // latest ones when a row scrolls back into view.
                  final e = _draft.exercises[i];
                  return Padding(
                    key: ValueKey(e.id),
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: EditorExerciseCard(
                      draft: _draft,
                      item: e,
                      supersetLetter: letters[e.supersetGroup],
                    ),
                  );
                },
              ),
              if (exercises.isEmpty)
                const SliverToBoxAdapter(
                  child: EmptyState(
                    icon: Icons.fitness_center,
                    title: 'Add your first exercise',
                    message: 'Then set the targets for each set.',
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.l,
                  Gap.xs,
                  Gap.l,
                  Gap.xl,
                ),
                sliver: SliverToBoxAdapter(
                  child: PrimaryButton(
                    tone: ButtonTone.ink,
                    label: 'Add exercises',
                    icon: Icons.add,
                    onPressed: _addExercises,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _header() {
    final t = context.tokens;
    final folder = (ref.watch(foldersProvider).valueOrNull ?? const [])
        .firstWhereOrNull((f) => f.id == _draft.routine.folderId);
    return Column(
      children: [
        TextField(
          controller: _name,
          focusNode: _nameFocus,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          maxLength: 80,
          style: context.textStyles.titleLarge,
          onChanged: (v) {
            _draft.setName(v);
            if (_nameMissing) setState(() => _nameMissing = false);
          },
          decoration: InputDecoration(
            hintText: 'Routine name',
            counterText: '',
            errorText: _nameMissing ? 'Enter a name' : null,
          ),
        ),
        const SizedBox(height: Gap.s),
        TextFormField(
          initialValue: _draft.routine.notes,
          minLines: 1,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          style: context.textStyles.bodyMedium,
          onChanged: _draft.setNotes,
          decoration: const InputDecoration(
            hintText: 'Notes (optional)',
            isDense: true,
          ),
        ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: Gap.xs),
          dense: true,
          leading: Icon(Icons.folder_outlined, color: t.textMuted),
          title: Text(
            folder?.name ?? 'No folder',
            style: context.textStyles.bodyMedium,
          ),
          trailing: Icon(Icons.expand_more, color: t.textMuted),
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final choice = await pickFolder(
              context,
              ref,
              current: _draft.routine.folderId,
            );
            if (choice != null && mounted) _draft.setFolder(choice.id);
          },
        ),
        const SizedBox(height: Gap.xs),
      ],
    );
  }
}
