import 'arm_demos.dart';
import 'cardio_demos.dart';
import 'core_demos.dart';
import 'figure.dart';
import 'full_body_demos.dart';
import 'leg_demos.dart';
import 'press_demos.dart';
import 'pull_demos.dart';
import 'shoulder_demos.dart';

/// Demos by the ID of the built-in exercise.
final Map<String, Demo> demoCatalog = {
  ...pressDemos,
  ...pullDemos,
  ...shoulderDemos,
  ...armDemos,
  ...coreDemos,
  ...legDemos,
  ...fullBodyDemos,
  ...cardioDemos,
};
