import 'package:flutter/material.dart';

import '../../domain/domain.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';
import 'exercise_demo.dart';

/// A round picture: the user's photo, a still of the demo, or an equipment icon.
class ExerciseThumbnail extends StatelessWidget {
  const ExerciseThumbnail(this.exercise, {super.key, this.size = 40});

  final Exercise exercise;
  final double size;

  static IconData _icon(Exercise e) => switch (e.equipment) {
    _ when e.primaryMuscle == Muscle.cardio => Icons.directions_run,
    Equipment.barbell || Equipment.dumbbell => Icons.fitness_center,
    Equipment.kettlebell => Icons.sports_gymnastics,
    Equipment.machine => Icons.precision_manufacturing_outlined,
    Equipment.cable => Icons.cable,
    Equipment.plate => Icons.album_outlined,
    Equipment.band => Icons.all_inclusive,
    Equipment.suspension => Icons.link,
    Equipment.none => Icons.accessibility_new,
    Equipment.other => Icons.sports_handball,
  };

  @override
  Widget build(BuildContext context) => ClipOval(
    child: ExerciseDemoImage(
      exercise,
      size: size,
      fallback: Center(
        child: Icon(
          _icon(exercise),
          size: size * 0.5,
          color: context.tokens.text,
        ),
      ),
    ),
  );
}

/// The demo or photo at the top of an exercise page. Empty without a picture.
class ExerciseHero extends StatelessWidget {
  const ExerciseHero(this.exercise, {super.key, this.aspectRatio = 16 / 10});

  final Exercise exercise;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) =>
      hasDemo(exercise.id) || exercise.imagePath != null
          ? ExerciseDemo(
            exercise,
            aspectRatio: aspectRatio,
            background: context.tokens.surface,
          )
          : const SizedBox.shrink();
}

/// One exercise of a workout or routine, with its number of sets.
class ExerciseSetsLine extends StatelessWidget {
  const ExerciseSetsLine({
    super.key,
    required this.name,
    required this.sets,
    this.exercise,
  });

  /// The width of the picture.
  static const double thumbnail = 32;

  final String name;
  final int sets;

  /// Null shows an empty disc, for example while the exercises load.
  final Exercise? exercise;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
    child: Row(
      children: [
        if (exercise case final exercise?)
          ExerciseThumbnail(exercise, size: thumbnail)
        else
          CircleAvatar(
            radius: thumbnail / 2,
            backgroundColor: context.tokens.raised,
          ),
        const SizedBox(width: Gap.m),
        Expanded(
          child: Text(
            '$sets × $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textStyles.bodyMedium,
          ),
        ),
      ],
    ),
  );
}

class ExerciseTile extends StatelessWidget {
  const ExerciseTile({
    super.key,
    required this.exercise,
    this.onTap,
    this.trailing,
    this.subtitle,
    this.isSelected = false,
  });

  final Exercise exercise;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Defaults to the primary muscle and the equipment.
  final String? subtitle;
  final bool isSelected;

  @override
  Widget build(BuildContext context) => ListTile(
    selected: isSelected,
    selectedColor: context.tokens.text,
    selectedTileColor: context.tokens.raised,
    leading: ExerciseThumbnail(exercise),
    title: Text(
      exercise.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.textStyles.bodyLarge?.copyWith(
        fontWeight: FontWeight.w500,
      ),
    ),
    subtitle: Text(
      subtitle ??
          '${exercise.primaryMuscle.label} · ${exercise.equipment.label}',
      style: context.textStyles.bodySmall?.copyWith(
        color: context.tokens.textMuted,
      ),
    ),
    trailing: trailing,
    onTap: onTap,
  );
}
