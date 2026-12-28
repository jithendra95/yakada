import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import '../repositories/drift_exercise_repository.dart';
import '../repositories/mappers.dart';
import 'seed_data.dart';

const exercisesAsset = 'assets/data/exercises.json';
const startersAsset = 'assets/data/starter_routines.json';

/// The `settings` key that stores the installed version of the exercise list.
const seedVersionKey = 'seed_version';

/// Installs and upgrades the built-in exercises.
class SeedService {
  SeedService(
    this._db, {
    required Future<String> Function(String asset) loadAsset,
    required DerivedDataService derived,
    Clock clock = DateTime.now,
  }) : _loadAsset = loadAsset,
       _derived = derived,
       _clock = clock;

  final AppDatabase _db;
  final Future<String> Function(String asset) _loadAsset;
  final DerivedDataService _derived;
  final Clock _clock;

  Future<List<SeedRoutine>> loadStarters() async =>
      parseStarterRoutines(await _loadAsset(startersAsset));

  /// Seeds an empty database, or upgrades when the asset is newer. An upgrade
  /// keeps pinned notes, rest durations, and custom exercises.
  Future<void> ensureSeeded() async {
    final seed = parseSeedExercises(await _loadAsset(exercisesAsset));
    await _db.transaction(() async {
      final row =
          await (_db.select(_db.settings)
            ..where((t) => t.key.equals(seedVersionKey))).getSingleOrNull();
      final installed = row == null ? null : jsonDecode(row.value) as int;
      if (installed != null && installed >= seed.version) return;

      final now = toMillis(_clock());
      final ids = [for (final e in seed.exercises) e.id];
      await (_db.delete(_db.exerciseMuscles)
        ..where((t) => t.exerciseId.isIn(ids))).go();
      await _db.batch((batch) {
        for (final e in seed.exercises) {
          final values = ExercisesCompanion.insert(
            id: e.id,
            name: e.name,
            equipment: e.equipment,
            type: e.type,
            usesBodyWeight: Value(e.usesBodyWeight),
            instructions: Value(jsonEncode(e.instructions)),
            createdAt: now,
          );
          batch.insert(
            _db.exercises,
            values,
            onConflict: DoUpdate(
              (_) => values.copyWith(createdAt: const Value.absent()),
            ),
          );
          batch.insertAll(
            _db.exerciseMuscles,
            muscleRows(e.id, e.primaryMuscle, e.secondaryMuscles),
          );
        }
        batch.insert(
          _db.settings,
          SettingsCompanion.insert(
            key: seedVersionKey,
            value: jsonEncode(seed.version),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });
      // An upgrade can change how an exercise counts body weight.
      if (installed != null) await _derived.recomputeAll();
    });
  }
}
