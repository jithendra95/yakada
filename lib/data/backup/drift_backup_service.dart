import 'package:drift/drift.dart';

import '../../core/epoch_day.dart';
import '../../domain/domain.dart';
import '../../shared/format/labels.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import '../repositories/drift_settings_repository.dart';
import '../repositories/mappers.dart';
import '../seed/seed_service.dart';
import 'backup_format.dart';
import 'csv_export.dart';

export 'backup_format.dart' show BackupException, BackupSummary;

/// Files hold every table except the workout in progress. Photo files stay on
/// the device.
class DriftBackupService implements BackupService {
  DriftBackupService(
    this.db, {
    required this.derived,
    required this.seed,
    required this.onDataReplaced,
  });

  final AppDatabase db;
  final DerivedDataService derived;
  final SeedService seed;
  final Future<void> Function() onDataReplaced;

  static const _active =
      "SELECT id FROM workouts WHERE status = '$statusActive'";

  /// Leaves out the active workout. Its clock would keep running in the file
  /// and return with hours or weeks on it.
  static const _exportFilters = {
    'workouts': "WHERE status <> '$statusActive'",
    'workout_exercises': 'WHERE workout_id NOT IN ($_active)',
    'workout_sets':
        'WHERE workout_exercise_id NOT IN (SELECT id FROM workout_exercises '
        'WHERE workout_id IN ($_active))',
    'rest_timers': 'WHERE workout_id NOT IN ($_active)',
  };

  @override
  Future<String> exportJson() async {
    // One transaction gives a consistent copy of all tables.
    final tables = await db.transaction(() async {
      final result = <String, TableDump>{};
      for (final table in db.allTables) {
        final name = table.actualTableName;
        final columns = [for (final c in table.$columns) c.name];
        final rows =
            await db
                .customSelect(
                  'SELECT ${columns.map((c) => '"$c"').join(', ')} '
                  'FROM "$name" ${_exportFilters[name] ?? ''} ORDER BY rowid',
                )
                .get();
        result[name] = (
          columns: columns,
          rows: [
            for (final row in rows) [for (final c in columns) row.data[c]],
          ],
        );
      }
      return result;
    });
    return encodeBackup(
      tables,
      schemaVersion: db.schemaVersion,
      exportedAt: DateTime.now(),
    );
  }

  @override
  Future<void> restoreJson(String json) async {
    final file = await decodeBackup(json, schemaVersion: db.schemaVersion);
    final foreignKeys = await _foreignKeys();
    final tables = validateTables(file, db, foreignKeys);

    try {
      await _replaceAll(foreignKeys, () async {
        for (final name in _parentsFirst(foreignKeys)) {
          final dump = tables[name];
          if (dump == null || dump.rows.isEmpty) continue;
          final sql =
              'INSERT INTO "$name" '
              '(${dump.columns.map((c) => '"$c"').join(', ')}) '
              'VALUES (${List.filled(dump.columns.length, '?').join(', ')})';
          await db.batch((batch) {
            for (final row in dump.rows) {
              batch.customStatement(sql, row);
            }
          });
        }
      });
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
        'The restore failed. Your data is unchanged.',
      );
    }
  }

  @override
  Future<void> deleteAllData() async =>
      _replaceAll(await _foreignKeys(), () async {});

  /// Empties every table, runs [fill], and installs missing built-in
  /// exercises. Any error rolls everything back.
  Future<void> _replaceAll(
    Map<String, List<ForeignKey>> foreignKeys,
    Future<void> Function() fill,
  ) async {
    await db.transaction(() async {
      final active = await db.customSelect(_active).get();
      if (active.isNotEmpty) {
        throw const BackupException(
          'Finish or discard the workout in progress first.',
        );
      }
      for (final name in _parentsFirst(foreignKeys).reversed) {
        await db.customStatement('DELETE FROM "$name"');
      }
      await fill();
      await seed.ensureSeeded();
    });
    db.notifyUpdates({for (final t in db.allTables) TableUpdate.onTable(t)});
    await onDataReplaced();
  }

  Future<Map<String, List<ForeignKey>>> _foreignKeys() async => {
    for (final table in db.allTables)
      table.actualTableName: [
        for (final row
            in await db
                .customSelect(
                  'PRAGMA foreign_key_list("${table.actualTableName}")',
                )
                .get())
          (
            column: row.read<String>('from'),
            table: row.read<String>('table'),
            target: row.read<String>('to'),
          ),
      ],
  };

  /// Every table comes after the tables it refers to.
  static List<String> _parentsFirst(Map<String, List<ForeignKey>> foreignKeys) {
    final ordered = <String>{};
    void visit(String table) {
      if (ordered.contains(table)) return;
      for (final key in foreignKeys[table] ?? const <ForeignKey>[]) {
        visit(key.table);
      }
      ordered.add(table);
    }

    foreignKeys.keys.forEach(visit);
    return ordered.toList();
  }

  @override
  Future<String> workoutsCsv() async {
    final settings = await DriftSettingsRepository(db).load();
    final weight = settings.weightUnit;
    final distance = settings.distanceUnit;
    final rows =
        await db
            .customSelect(
              '''
      SELECT w.id AS workout_id, w.title, w.notes AS workout_notes,
        w.started_at, w.duration_s AS workout_duration_s,
        we.id AS item_id, we.superset_group, we.notes AS exercise_notes,
        e.name, e.type AS exercise_type,
        s.type AS set_type, s.weight_kg, s.reps, s.distance_m, s.duration_s,
        s.rpe
      FROM workouts w
      LEFT JOIN workout_exercises we ON we.workout_id = w.id
      LEFT JOIN exercises e ON e.id = we.exercise_id
      LEFT JOIN workout_sets s
        ON s.workout_exercise_id = we.id AND s.is_completed = 1
      WHERE w.status = '$statusCompleted'
      ORDER BY w.started_at, w.id, we.position, we.id, s.position, s.id
      ''',
              readsFrom: {
                db.workouts,
                db.workoutExercises,
                db.workoutSets,
                db.exercises,
              },
            )
            .get();

    final result = <List<Object?>>[
      [
        'Date',
        'Start time',
        'Workout',
        'Duration (min)',
        'Workout notes',
        'Exercise',
        'Superset',
        'Exercise notes',
        'Set',
        'Set type',
        'Weight (${weight.label})',
        'Reps',
        'Distance (${distance.label})',
        'Time (s)',
        'RPE',
      ],
    ];
    String? item;
    var number = 0;
    for (final row in rows) {
      final start = fromMillis(row.read<int>('started_at'));
      final itemId = row.readNullable<String>('item_id');
      if (itemId != item) number = 0;
      item = itemId;
      final setType = SetType.values.asNameMap()[row.data['set_type']];
      final weightKg = row.readNullable<double>('weight_kg');
      final distanceM = row.readNullable<double>('distance_m');
      final superset = row.readNullable<int>('superset_group');
      result.add([
        csvDate(start),
        csvTime(start),
        csvText(row.read<String>('title')),
        (row.read<int>('workout_duration_s') / 60).round(),
        csvText(row.readNullable<String>('workout_notes')),
        csvText(row.readNullable<String>('name')),
        superset == null ? null : superset + 1,
        csvText(row.readNullable<String>('exercise_notes')),
        setType == null ? null : ++number,
        setType?.name,
        csvNumber(weightKg == null ? null : weightToDisplay(weightKg, weight)),
        row.readNullable<int>('reps'),
        csvNumber(
          distanceM == null ? null : distanceToDisplay(distanceM, distance),
        ),
        row.readNullable<int>('duration_s'),
        csvNumber(row.readNullable<double>('rpe')),
      ]);
    }
    return toCsv(result);
  }

  @override
  Future<String> measurementsCsv() async {
    final settings = await DriftSettingsRepository(db).load();
    final weight = settings.weightUnit;
    final length = settings.lengthUnit;
    final days =
        await (db.select(db.measurements)
          ..orderBy([(t) => OrderingTerm.asc(t.day)])).get();
    final values = <(int, BodyMetric), double>{
      for (final v in await db.select(db.measurementValues).get())
        (v.day, v.metric): v.value,
    };
    String unit(BodyMetric m) => switch (m) {
      BodyMetric.bodyWeight => weight.label,
      BodyMetric.bodyFat => '%',
      _ => length.label,
    };
    double display(BodyMetric m, double v) => switch (m) {
      BodyMetric.bodyWeight => weightToDisplay(v, weight),
      BodyMetric.bodyFat => v,
      _ => lengthToDisplay(v, length),
    };
    return toCsv([
      [
        'Date',
        for (final m in BodyMetric.values) '${m.label} (${unit(m)})',
        'Note',
      ],
      for (final row in days)
        [
          csvDate(dateFromEpochDay(row.day)),
          for (final m in BodyMetric.values)
            csvNumber(switch (values[(row.day, m)]) {
              null => null,
              final v => display(m, v),
            }),
          csvText(row.note),
        ],
    ]);
  }
}
