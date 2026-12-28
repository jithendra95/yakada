import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/haptics.dart';
import '../features/live/presentation/minimised_workout_bar.dart';

class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    // The tabs draw behind the floating workout card. The scaffold adds the
    // height of everything below to the bottom padding of their `MediaQuery`,
    // so each scroll view of a tab must end with that padding.
    extendBody: true,
    body: shell,
    bottomNavigationBar: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const MinimisedWorkoutBar(),
        const Divider(),
        NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (index) {
            Haptics.selection();
            shell.goBranch(index, initialLocation: index == shell.currentIndex);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.fitness_center),
              label: 'Workout',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ],
    ),
  );
}
