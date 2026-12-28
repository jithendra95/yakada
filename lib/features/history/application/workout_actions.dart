import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../shared/shared.dart';

enum _Action { repeat, edit, saveAsRoutine, delete }

/// Shows the menu of a completed workout and runs the chosen action.
/// [onDelete] runs after the user confirms and before the workout goes away.
Future<void> showWorkoutActions(
  BuildContext context,
  WidgetRef ref, {
  required String workoutId,
  required String title,
  VoidCallback? onDelete,
}) async {
  final action = await showActionSheet<_Action>(
    context,
    title: title,
    actions: const [
      SheetAction(
        value: _Action.repeat,
        label: 'Repeat workout',
        icon: Icons.replay,
      ),
      SheetAction(
        value: _Action.edit,
        label: 'Edit workout',
        icon: Icons.edit_outlined,
      ),
      SheetAction(
        value: _Action.saveAsRoutine,
        label: 'Save as routine',
        icon: Icons.playlist_add,
      ),
      SheetAction(
        value: _Action.delete,
        label: 'Delete workout',
        icon: Icons.delete_outline,
        isDestructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Action.repeat:
      await WorkoutLauncher.repeatWorkout(context, ref, workoutId);
    case _Action.edit:
      await context.push(Routes.workoutEdit(workoutId));
    case _Action.saveAsRoutine:
      final router = GoRouter.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final id = await router.push<String>(
        Routes.routineNew(fromWorkout: workoutId),
      );
      if (id == null) return;
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Routine saved'),
          action: SnackBarAction(
            label: 'View',
            onPressed: () => router.push(Routes.routine(id)),
          ),
        ),
      );
    case _Action.delete:
      await _delete(context, ref, workoutId, onDelete);
  }
}

Future<void> _delete(
  BuildContext context,
  WidgetRef ref,
  String workoutId,
  VoidCallback? onDelete,
) async {
  final repository = ref.read(workoutRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await confirmDialog(
    context,
    title: 'Delete this workout?',
    message:
        'The app removes it from your history and recalculates your records. '
        'You cannot undo this.',
    confirmLabel: 'Delete',
    isDestructive: true,
  );
  if (!confirmed) return;
  onDelete?.call();
  try {
    await repository.delete(workoutId);
    messenger.showSnackBar(const SnackBar(content: Text('Workout deleted')));
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not delete the workout')),
    );
  }
}
