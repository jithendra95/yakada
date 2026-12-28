import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../domain/domain.dart';
import '../widgets/dialogs.dart';
import 'live_navigation.dart';

enum _Conflict { resume, discard, cancel }

/// Starts a workout and opens the live logger. If a workout is active, the user
/// chooses to resume it, discard it, or cancel.
abstract final class WorkoutLauncher {
  static Future<void> startEmpty(BuildContext c, WidgetRef ref) =>
      _start(c, ref, (repository) => repository.startEmpty());

  static Future<void> startRoutine(
    BuildContext c,
    WidgetRef ref,
    String routineId,
  ) => _start(c, ref, (repository) => repository.startFromRoutine(routineId));

  static Future<void> repeatWorkout(
    BuildContext c,
    WidgetRef ref,
    String workoutId,
  ) => _start(c, ref, (repository) => repository.startFromWorkout(workoutId));

  static Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    Future<String> Function(ActiveWorkoutRepository) start,
  ) async {
    try {
      final isReady = await _startOrResume(context, ref, start);
      if (isReady && context.mounted) openLiveWorkout(context);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not start the workout. Try again.'),
          ),
        );
    }
  }

  /// Returns true if a workout is active and should open.
  static Future<bool> _startOrResume(
    BuildContext context,
    WidgetRef ref,
    Future<String> Function(ActiveWorkoutRepository) start,
  ) async {
    final repository = ref.read(activeWorkoutRepositoryProvider);
    final notifications = ref.read(notificationServiceProvider);
    try {
      await start(repository);
    } on ActiveWorkoutExists {
      if (!context.mounted) return false;
      final choice = await showActionSheet<_Conflict>(
        context,
        title: 'A workout is in progress',
        message: 'Finish or discard it before you start another one.',
        actions: const [
          SheetAction(
            value: _Conflict.resume,
            label: 'Resume workout',
            icon: Icons.play_arrow,
          ),
          SheetAction(
            value: _Conflict.discard,
            label: 'Discard and start new',
            icon: Icons.delete_outline,
            isDestructive: true,
          ),
          SheetAction(
            value: _Conflict.cancel,
            label: 'Cancel',
            icon: Icons.close,
          ),
        ],
      );
      if (choice == null || choice == _Conflict.cancel) return false;
      if (choice == _Conflict.discard) {
        await notifications.cancelRest();
        await repository.discard();
        await start(repository);
      }
    }
    return true;
  }
}
