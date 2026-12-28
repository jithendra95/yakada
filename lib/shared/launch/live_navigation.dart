import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';

/// Shows the live workout. Returns to it if it is already open below the
/// current screen, so the stack never holds it twice.
void openLiveWorkout(BuildContext context) {
  final router = GoRouter.of(context);
  final matches = router.routerDelegate.currentConfiguration.matches;
  if (matches.any((m) => m.matchedLocation == Routes.live)) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.settings.name == Routes.live || route.isFirst);
  } else {
    router.push(Routes.live);
  }
}
