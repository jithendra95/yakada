import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../../../shared/shared.dart';

class ExerciseHowToTab extends StatelessWidget {
  const ExerciseHowToTab({super.key, required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final steps = exercise.instructions;
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      children: [
        ExerciseHero(exercise),
        const SizedBox(height: Gap.s),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Muscles', padding: EdgeInsets.zero),
              const SizedBox(height: Gap.m),
              Center(
                child: BodyMap(
                  intensity: {
                    for (final m in exercise.secondaryMuscles) m: 0.45,
                    exercise.primaryMuscle: 1,
                  },
                ),
              ),
              const SizedBox(height: Gap.m),
              Wrap(
                spacing: Gap.s,
                runSpacing: Gap.s,
                children: [
                  MuscleChip(exercise.primaryMuscle, isPrimary: true),
                  for (final m in exercise.secondaryMuscles) MuscleChip(m),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Steps', padding: EdgeInsets.zero),
              const SizedBox(height: Gap.s),
              if (steps.isEmpty)
                Text(
                  'No instructions for this exercise.',
                  style: context.textStyles.bodyMedium?.copyWith(
                    color: t.textMuted,
                  ),
                ),
              for (final (i, step) in steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.raised,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: context.textStyles.labelMedium,
                        ),
                      ),
                      const SizedBox(width: Gap.m),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            step,
                            style: context.textStyles.bodyLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gap.s),
        Panel(
          child: Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Equipment',
                  value: exercise.equipment.label,
                ),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: StatTile(label: 'Type', value: exercise.type.label),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
