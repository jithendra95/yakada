import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../application/exercise_providers.dart';
import '../widgets/exercise_history_tab.dart';
import '../widgets/exercise_how_to_tab.dart';
import '../widgets/exercise_summary_tab.dart';
import '../widgets/prompt_text.dart';
import '../widgets/rest_choice.dart';

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lookup = ref.watch(exerciseLookupProvider(exerciseId));
    if (lookup.valueOrNull case final exercise?) {
      return DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text(exercise.name, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'More',
                icon: const Icon(Icons.more_vert),
                onPressed: () => _openMenu(context, ref, exercise),
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Summary'),
                Tab(text: 'History'),
                Tab(text: 'How to'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              ExerciseSummaryTab(exercise: exercise),
              ExerciseHistoryTab(exercise: exercise),
              ExerciseHowToTab(exercise: exercise),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(),
      body: switch (lookup) {
        AsyncData() => const EmptyState(
          icon: Icons.search_off,
          title: 'Exercise not found',
          message: 'It may have been deleted.',
        ),
        AsyncError() => ErrorRetry(
          onRetry: () => ref.invalidate(exerciseLookupProvider(exerciseId)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Exercise exercise,
  ) async {
    final repository = ref.read(exerciseRepositoryProvider);
    final fallback = ref.read(settingsProvider).defaultRestSeconds;
    final action = await showActionSheet<_Action>(
      context,
      title: exercise.name,
      actions: [
        SheetAction(
          value: _Action.rest,
          label: 'Rest timer',
          subtitle: restLabel(exercise.restSeconds, fallback: fallback),
          icon: Icons.timer_outlined,
        ),
        SheetAction(
          value: _Action.note,
          label: exercise.pinnedNote == null ? 'Add pinned note' : 'Edit note',
          subtitle: 'Shows in every workout with this exercise',
          icon: Icons.push_pin_outlined,
        ),
        if (exercise.isCustom && !exercise.isArchived)
          const SheetAction(
            value: _Action.edit,
            label: 'Edit',
            icon: Icons.edit_outlined,
          ),
        const SheetAction(
          value: _Action.duplicate,
          label: 'Duplicate',
          icon: Icons.copy_outlined,
        ),
        if (exercise.isCustom && !exercise.isArchived)
          const SheetAction(
            value: _Action.delete,
            label: 'Delete',
            icon: Icons.delete_outline,
            isDestructive: true,
          ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _Action.rest:
        final choice = await showRestChoice(
          context,
          current: exercise.restSeconds,
          fallback: fallback,
        );
        if (choice != null) {
          await repository.setRestSeconds(exercise.id, choice.seconds);
        }
      case _Action.note:
        final text = await promptText(
          context,
          title: 'Pinned note',
          initial: exercise.pinnedNote ?? '',
          hint: 'Seat height 4, narrow grip',
          allowEmpty: true,
          maxLines: 5,
        );
        if (text != null) await repository.setPinnedNote(exercise.id, text);
      case _Action.edit:
        await context.push(Routes.exerciseEdit(exercise.id));
      case _Action.duplicate:
        final id = await context.push<String>(
          Routes.exerciseNew(duplicateOf: exercise.id),
        );
        if (id != null && context.mounted) {
          context.pushReplacement(Routes.exercise(id));
        }
      case _Action.delete:
        await _delete(context, repository, exercise);
    }
  }

  Future<void> _delete(
    BuildContext context,
    ExerciseRepository repository,
    Exercise exercise,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete ${exercise.name}?',
      message: 'Logged workouts and routines keep it.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // Leave first, so the screen never shows "not found" on the way out.
    context.pop();
    await repository.archive(exercise.id);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Removed from the exercise list. Its history stays.'),
      ),
    );
  }
}

enum _Action { rest, note, edit, duplicate, delete }
