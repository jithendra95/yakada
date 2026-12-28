import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';

/// Opens the exercise library in picker mode. Returns the IDs in the order of
/// selection, or null if the user cancels.
Future<List<String>?> pickExercises(BuildContext c, {bool single = false}) =>
    c.push<List<String>>(Routes.exercisePicker(single: single));
