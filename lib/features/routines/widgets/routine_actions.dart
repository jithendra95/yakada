import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../data/providers.dart';
import '../../../domain/domain.dart';
import '../../../shared/shared.dart';
import '../../exercises/widgets/prompt_text.dart';

enum _Action { edit, duplicate, move, delete }

/// Shows the routine menu and runs the choice. [onBeforeDelete] runs after the
/// user confirms, so a detail screen can close first.
Future<void> showRoutineMenu(
  BuildContext context,
  WidgetRef ref,
  Routine routine, {
  VoidCallback? onBeforeDelete,
}) async {
  final repository = ref.read(routineRepositoryProvider);
  final action = await showActionSheet<_Action>(
    context,
    title: routine.name,
    actions: const [
      SheetAction(
        value: _Action.edit,
        label: 'Edit',
        icon: Icons.edit_outlined,
      ),
      SheetAction(
        value: _Action.duplicate,
        label: 'Duplicate',
        icon: Icons.copy_outlined,
      ),
      SheetAction(
        value: _Action.move,
        label: 'Move to folder',
        icon: Icons.drive_file_move_outlined,
      ),
      SheetAction(
        value: _Action.delete,
        label: 'Delete',
        icon: Icons.delete_outline,
        isDestructive: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _Action.edit:
      await context.push(Routes.routineEdit(routine.id));
    case _Action.duplicate:
      final messenger = ScaffoldMessenger.of(context);
      await repository.duplicate(routine.id);
      messenger.showSnackBar(
        SnackBar(content: Text('Copied ${routine.name}.')),
      );
    case _Action.move:
      final target = await pickFolder(context, ref, current: routine.folderId);
      if (target == null || target.id == routine.folderId) return;
      // The repository clamps the position, so this appends.
      await repository.moveRoutine(
        routine.id,
        folderId: target.id,
        position: 1 << 30,
      );
    case _Action.delete:
      final confirmed = await confirmDialog(
        context,
        title: 'Delete ${routine.name}?',
        message: 'Your logged workouts stay.',
        confirmLabel: 'Delete',
        isDestructive: true,
      );
      if (!confirmed) return;
      onBeforeDelete?.call();
      await repository.delete(routine.id);
  }
}

/// Returns the chosen folder, where a null ID means no folder. Returns null if
/// the user cancels.
Future<({String? id})?> pickFolder(
  BuildContext context,
  WidgetRef ref, {
  required String? current,
}) async {
  final folders = await ref.read(foldersProvider.future);
  if (!context.mounted) return null;
  final choice = await showActionSheet<({String? id, bool create})>(
    context,
    title: 'Folder',
    actions: [
      SheetAction(
        value: (id: null, create: false),
        label: 'No folder',
        icon: Icons.folder_off_outlined,
        isSelected: current == null,
      ),
      for (final f in folders)
        SheetAction(
          value: (id: f.id, create: false),
          label: f.name,
          icon: Icons.folder_outlined,
          isSelected: f.id == current,
        ),
      const SheetAction(
        value: (id: null, create: true),
        label: 'New folder',
        icon: Icons.create_new_folder_outlined,
      ),
    ],
  );
  if (choice == null) return null;
  if (!choice.create) return (id: choice.id);
  if (!context.mounted) return null;
  final id = await createFolder(context, ref);
  return id == null ? null : (id: id);
}

/// Asks for a name and creates a folder. Returns its ID.
Future<String?> createFolder(BuildContext context, WidgetRef ref) async {
  final repository = ref.read(routineRepositoryProvider);
  final name = await promptText(
    context,
    title: 'New folder',
    hint: 'Folder name',
    confirmLabel: 'Create',
  );
  return name == null ? null : repository.createFolder(name);
}
