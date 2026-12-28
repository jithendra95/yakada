import 'dart:convert';

import '../../domain/models/models.dart';

typedef SeedRoutineSet = ({SetType type, SetTargets targets});

typedef SeedRoutineExercise =
    ({
      String exerciseId,
      int? restSeconds,
      int? superset,
      List<SeedRoutineSet> sets,
    });

typedef SeedRoutine =
    ({
      String id,
      String name,
      String? notes,
      List<SeedRoutineExercise> exercises,
    });

/// Parses `exercises.json`. Throws on unknown enum names.
({int version, List<Exercise> exercises}) parseSeedExercises(String source) {
  final root = jsonDecode(source) as Map<String, Object?>;
  return (
    version: root['version']! as int,
    exercises: [
      for (final e in (root['exercises']! as List).cast<Map<String, Object?>>())
        Exercise(
          id: e['id']! as String,
          name: e['name']! as String,
          equipment: Equipment.values.byName(e['equipment']! as String),
          type: ExerciseType.values.byName(e['type']! as String),
          usesBodyWeight: e['bw'] as bool? ?? false,
          primaryMuscle: Muscle.values.byName(e['primary']! as String),
          secondaryMuscles: [
            for (final m in e['secondary'] as List? ?? const [])
              Muscle.values.byName(m as String),
          ],
          instructions: (e['steps'] as List? ?? const []).cast<String>(),
        ),
    ],
  );
}

/// Parses `starter_routines.json`.
List<SeedRoutine> parseStarterRoutines(String source) {
  final root = jsonDecode(source) as Map<String, Object?>;
  return [
    for (final r in (root['routines']! as List).cast<Map<String, Object?>>())
      (
        id: r['id']! as String,
        name: r['name']! as String,
        notes: r['notes'] as String?,
        exercises: [
          for (final e
              in (r['exercises']! as List).cast<Map<String, Object?>>())
            (
              exerciseId: e['exerciseId']! as String,
              restSeconds: e['restSeconds'] as int?,
              superset: e['superset'] as int?,
              sets: [
                for (final s
                    in (e['sets']! as List).cast<Map<String, Object?>>())
                  (
                    type: SetType.values.byName(
                      s['type'] as String? ?? 'normal',
                    ),
                    targets: SetTargets(
                      repsMin: s['repsMin'] as int?,
                      repsMax: s['repsMax'] as int?,
                      durationS: s['durationS'] as int?,
                    ),
                  ),
              ],
            ),
        ],
      ),
  ];
}
