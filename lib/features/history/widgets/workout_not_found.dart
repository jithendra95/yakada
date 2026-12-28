import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../shared/shared.dart';

/// For IDs of deleted or unknown workouts.
class WorkoutNotFound extends StatelessWidget {
  const WorkoutNotFound({super.key});

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.search_off,
    title: 'Workout not found',
    message: 'It may have been deleted.',
    action: OutlinedButton(
      onPressed:
          () => context.canPop() ? context.pop() : context.go(Routes.home),
      child: const Text('Go back'),
    ),
  );
}
