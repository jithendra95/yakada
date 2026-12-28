import 'dart:convert';
import 'dart:isolate';

import 'package:drift/drift.dart';

import '../db/database.dart';
import '../seed/seed_service.dart';

/// Marks a file as a backup of this app.
const backupApp = 'yakada';

/// The marker in backups from version 0.4.0 or earlier, before the rename.
const _oldBackupApp = 'my_workout';

/// Version of the file layout. The table layout has its own `schemaVersion`.
const backupFormat = 1;

/// A backup or restore problem. [message] is ready for the user.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

/// What a backup contains, for the restore dialog.
class BackupSummary {
  const BackupSummary({
    required this.workouts,
    required this.routines,
    required this.measurements,
    this.exportedAt,
  });

  final int workouts;
  final int routines;
  final int measurements;
  final DateTime? exportedAt;
}

typedef TableDump = ({List<String> columns, List<List<Object?>> rows});

/// A checked file header with raw tables. Rows are unchecked until
/// [validateTables] accepts them.
class BackupFile {
  const BackupFile({
    required this.schemaVersion,
    required this.tables,
    this.exportedAt,
  });

  final int schemaVersion;
  final Map<String, TableDump> tables;
  final DateTime? exportedAt;

  BackupSummary get summary {
    int count(String table) => tables[table]?.rows.length ?? 0;
    return BackupSummary(
      workouts: count('workouts'),
      routines: count('routines'),
      measurements: count('measurements'),
      exportedAt: exportedAt,
    );
  }
}

const _notABackup = BackupException('This file is not a Yakada backup.');

BackupException _damaged(String where) =>
    BackupException('The backup is damaged ($where). Your data is unchanged.');

/// A large history takes long enough to drop frames, so it leaves the UI
/// isolate. Starting an isolate costs more than a small file.
Future<T> _offload<T>(bool isLarge, T Function() work) async =>
    isLarge ? Isolate.run(work) : work();

Future<String> encodeBackup(
  Map<String, TableDump> tables, {
  required int schemaVersion,
  required DateTime exportedAt,
}) {
  final root = {
    'app': backupApp,
    'format': backupFormat,
    'schemaVersion': schemaVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'tables': {
      for (final MapEntry(:key, :value) in tables.entries)
        key: {'columns': value.columns, 'rows': value.rows},
    },
  };
  final rows = tables.values.fold(0, (sum, t) => sum + t.rows.length);
  return _offload(rows > 2000, () => jsonEncode(root));
}

/// Reads the file and checks its header and structure. Throws
/// [BackupException] for foreign, damaged, or newer files.
Future<BackupFile> decodeBackup(
  String source, {
  required int schemaVersion,
}) async {
  final Object? root;
  try {
    root = await _offload(source.length > 200000, () => jsonDecode(source));
  } on FormatException {
    throw _notABackup;
  }
  if (root is! Map) throw _notABackup;
  final app = root['app'];
  if (app != backupApp && app != _oldBackupApp) throw _notABackup;
  final format = root['format'];
  final schema = root['schemaVersion'];
  if (format is! int || schema is! int || format < 1 || schema < 1) {
    throw _damaged('header');
  }
  if (format > backupFormat || schema > schemaVersion) {
    throw const BackupException(
      'A newer version of Yakada made this backup. Update the app first.',
    );
  }
  final tables = root['tables'];
  if (tables is! Map) throw _damaged('tables');
  final exportedAt = root['exportedAt'];
  return BackupFile(
    schemaVersion: schema,
    exportedAt:
        exportedAt is String ? DateTime.tryParse(exportedAt)?.toLocal() : null,
    tables: {
      for (final MapEntry(:key, :value) in tables.entries)
        key as String: _table(key, value),
    },
  );
}

TableDump _table(String name, Object? value) {
  if (value case {
    'columns': final List<Object?> columns,
    'rows': final List<Object?> rows,
  }) {
    if (columns.every((c) => c is String) &&
        columns.toSet().length == columns.length &&
        rows.every((r) => r is List<Object?> && r.length == columns.length)) {
      return (columns: columns.cast<String>(), rows: rows.cast());
    }
  }
  throw _damaged(name);
}

typedef ForeignKey = ({String column, String table, String target});

/// Checks every value, key, and reference against the live schema, and returns
/// the tables with values that sqlite can bind. Touches no data.
Map<String, TableDump> validateTables(
  BackupFile file,
  AppDatabase db,
  Map<String, List<ForeignKey>> foreignKeys,
) {
  final known = {for (final t in db.allTables) t.actualTableName: t};
  for (final name in file.tables.keys) {
    if (!known.containsKey(name)) throw _damaged('unknown table $name');
  }
  final result = <String, TableDump>{};
  for (final MapEntry(key: name, value: table) in known.entries) {
    final dump = file.tables[name];
    if (dump == null) {
      // An older schema can lack a table that exists now.
      if (file.schemaVersion < db.schemaVersion) continue;
      throw _damaged('missing table $name');
    }
    result[name] = _validateTable(name, table, dump);
  }
  _checkReferences(result, foreignKeys);
  _checkRules(result);
  return result;
}

TableDump _validateTable(
  String name,
  TableInfo<Table, Object?> table,
  TableDump dump,
) {
  final columns = <GeneratedColumn>[];
  for (final column in dump.columns) {
    final known = table.columnsByName[column];
    if (known == null) throw _damaged('unknown column $name.$column');
    columns.add(known);
  }
  for (final column in table.$columns) {
    if (column.requiredDuringInsert && !dump.columns.contains(column.name)) {
      throw _damaged('missing column $name.${column.name}');
    }
  }
  final rows = [
    for (final row in dump.rows)
      [
        for (final (i, value) in row.indexed)
          _validateCell(name, columns[i], value),
      ],
  ];

  final key = [
    for (final column in table.$primaryKey) dump.columns.indexOf(column.name),
  ];
  final seen = <String>{};
  for (final row in rows) {
    if (key.any((i) => i < 0 || row[i] == null) ||
        !seen.add(jsonEncode([for (final i in key) row[i]]))) {
      throw _damaged('duplicate or missing key in $name');
    }
  }
  return (columns: dump.columns, rows: rows);
}

/// Year 1 to 9999. `DateTime` throws outside its range, which would break
/// every screen that shows the row.
bool _isInstant(int ms) => ms > -62135596800000 && ms < 253402300800000;

bool _isDay(int day) => day > -719163 && day < 2932897;

const _instants = {
  'created_at',
  'updated_at',
  'started_at',
  'completed_at',
  'achieved_at',
  'ends_at',
  'clock_running_since',
};

const _nonNegative = {
  'weight_kg',
  'reps',
  'duration_s',
  'distance_m',
  'rest_seconds',
};

Object? _validateCell(String table, GeneratedColumn column, Object? value) {
  Never fail() => throw _damaged('$table.${column.name}');

  if (value == null) return column.$nullable ? null : fail();
  switch (column.type) {
    case DriftSqlType.string:
      if (value is! String) fail();
    case DriftSqlType.bool:
      if (value != 0 && value != 1) fail();
    case DriftSqlType.int:
      if (value is! int) fail();
      if (value < 0 && _nonNegative.contains(column.name)) fail();
      if (_instants.contains(column.name) && !_isInstant(value)) fail();
      if (column.name == 'day' && !_isDay(value)) fail();
    case DriftSqlType.double:
      if (value is! num || !value.isFinite) fail();
      if (value < 0 && _nonNegative.contains(column.name)) fail();
      value = value.toDouble();
    default:
      fail();
  }
  if (column case GeneratedColumnWithTypeConverter(:final converter)) {
    try {
      converter.fromSql(value);
    } catch (_) {
      fail();
    }
  }
  return value;
}

void _checkReferences(
  Map<String, TableDump> tables,
  Map<String, List<ForeignKey>> foreignKeys,
) {
  final targets = <(String, String), Set<Object?>>{};
  Set<Object?> valuesOf(String table, String column) =>
      targets.putIfAbsent((table, column), () {
        final dump = tables[table];
        final i = dump?.columns.indexOf(column) ?? -1;
        return i < 0 ? {} : {for (final row in dump!.rows) row[i]};
      });

  for (final MapEntry(key: name, value: dump) in tables.entries) {
    for (final key in foreignKeys[name] ?? const <ForeignKey>[]) {
      final i = dump.columns.indexOf(key.column);
      if (i < 0) continue;
      final allowed = valuesOf(key.table, key.target);
      if (dump.rows.any((r) => r[i] != null && !allowed.contains(r[i]))) {
        throw _damaged('$name.${key.column}');
      }
    }
  }
}

/// Rules that the column types do not express.
void _checkRules(Map<String, TableDump> tables) {
  Iterable<Object?> column(String table, String name) {
    final dump = tables[table];
    final i = dump?.columns.indexOf(name) ?? -1;
    return i < 0 ? const [] : dump!.rows.map((r) => r[i]);
  }

  final statuses = column('workouts', 'status').toList();
  if (statuses.any((s) => s != statusActive && s != statusCompleted) ||
      statuses.where((s) => s == statusActive).length > 1) {
    throw _damaged('workouts.status');
  }
  if (column('rest_timers', 'id').any((id) => id != 1)) {
    throw _damaged('rest_timers.id');
  }
  for (final steps in column('exercises', 'instructions')) {
    if (_tryDecode(steps! as String) case final List<Object?> list
        when list.every((s) => s is String)) {
      continue;
    }
    throw _damaged('exercises.instructions');
  }
  final settings = tables['settings'];
  if (settings != null) {
    final key = settings.columns.indexOf('key');
    final value = settings.columns.indexOf('value');
    for (final row in settings.rows) {
      // The app reads this version on every start and expects a number.
      if (row[key] == seedVersionKey &&
          _tryDecode(row[value]! as String) is! int) {
        throw _damaged('settings.$seedVersionKey');
      }
    }
  }
}

Object? _tryDecode(String source) {
  try {
    return jsonDecode(source);
  } on FormatException {
    return null;
  }
}
