import '../../domain/domain.dart';
import 'csv_reader.dart';
import 'hevy_dates.dart';

const _noStart = 'The start time is missing or not readable';
const _openDate = 'The date can mean day/month or month/day';
const _noExercise = 'The exercise name is missing';
const _badNumber = 'A number is not readable';
const _noValues = 'The set has no weight, reps, time, or distance';
const _extraCells = 'The row has more cells than the header';
const _badEnd = 'The end time is not readable, so the duration is 0';
const _badType = 'The set type is unknown, so the set is a normal set';
const _badRpe = 'The RPE is not between 1 and 10, so it is left out';

/// Every ID of an imported workout starts with this.
const hevyIdPrefix = 'hevy_';

/// Hashes [text] the same way on every device and in every version. The hash
/// is part of stored IDs, so it must never change (FNV-1a, 64 bits).
String stableHash(String text) {
  var hash = 0xcbf29ce484222325;
  for (final unit in text.codeUnits) {
    hash = (hash ^ (unit & 0xFF)) * 0x100000001b3;
    hash = (hash ^ (unit >> 8)) * 0x100000001b3;
  }
  String hex(int v) => v.toRadixString(16).padLeft(8, '0');
  return hex(hash >>> 32) + hex(hash & 0xFFFFFFFF);
}

/// The start minute as local clock time. A new time zone does not change it.
String hevyMinuteKey(DateTime start) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '$hevyIdPrefix${start.year.toString().padLeft(4, '0')}'
      '${two(start.month)}${two(start.day)}'
      '${two(start.hour)}${two(start.minute)}';
}

String hevyWorkoutId(DateTime start, String title) =>
    '${hevyMinuteKey(start)}_${stableHash(title)}';

/// Reads a Hevy workout export: one row per set, columns in any order.
///
/// Throws [ImportException] if the text is no such file. Rows with problems
/// are counted in [ImportFile.skipped] or [ImportFile.warnings].
ImportFile parseHevyCsv(String text) {
  final List<CsvRecord> records;
  try {
    records = readCsv(text);
  } on FormatException catch (error) {
    throw ImportException(
      'This file is damaged or incomplete. ${error.message}',
    );
  }
  if (records.isEmpty) throw const ImportException('This file is empty.');
  return _HevyParser(records).parse();
}

/// Column names with the factor to the stored unit.
const _weightColumns = {
  'weight_kg': 1.0,
  'weight_lbs': kgPerLb,
  'weight_lb': kgPerLb,
};
const _distanceColumns = {
  'distance_km': 1000.0,
  'distance_miles': metresPerMile,
  'distance_mi': metresPerMile,
  'distance_meters': 1.0,
  'distance_metres': 1.0,
  'distance_m': 1.0,
};

class _BadRow implements Exception {
  const _BadRow(this.reason);
  final String reason;
}

class _Workout {
  _Workout(this.id, this.title, this.start);

  final String id;
  final String title;
  final DateTime start;
  int? durationS;
  String? notes;
  final List<_Block> blocks = [];
  final Map<String, int> supersets = {};
}

class _Block {
  _Block(this.title, this.superset);

  final String title;
  final String superset;
  final Set<String> notes = {};
  final List<ImportedSet> sets = [];
  int? lastIndex;
}

class _HevyParser {
  _HevyParser(this.records) {
    for (final (i, name) in records.first.cells.indexed) {
      final key = name.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
      columns.putIfAbsent(key, () => i);
    }
  }

  final List<CsvRecord> records;
  final Map<String, int> columns = {};
  final Map<String, _Workout> workouts = {};
  final Map<String, ({int rows, int line})> skipped = {};
  final Map<String, ({int rows, int line})> warnings = {};

  /// Every row of a workout repeats its times.
  final Map<String, DateTime?> dates = {};
  NumericDateOrder? order;

  ImportFile parse() {
    _checkHeader();
    final rows = records.skip(1);
    order = numericDateOrder({
      for (final row in rows) ...[
        _cell(row, 'start_time'),
        _cell(row, 'end_time'),
      ],
    });
    for (final row in rows) {
      try {
        _read(row);
      } on _BadRow catch (problem) {
        _count(skipped, problem.reason, row);
      }
    }
    return ImportFile(
      workouts: [for (final w in workouts.values) _build(w)],
      weightUnit:
          columns.containsKey('weight_kg') ||
                  !_weightColumns.keys.any(columns.containsKey)
              ? WeightUnit.kg
              : WeightUnit.lb,
      distanceUnit:
          columns.containsKey('distance_miles') ||
                  columns.containsKey('distance_mi')
              ? DistanceUnit.mi
              : DistanceUnit.km,
      skipped: _issues(skipped),
      warnings: _issues(warnings),
    );
  }

  void _checkHeader() {
    final missing = [
      for (final name in const ['start_time', 'exercise_title'])
        if (!columns.containsKey(name)) name,
    ];
    final hasValues = [
      ..._weightColumns.keys,
      ..._distanceColumns.keys,
      'reps',
      'duration_seconds',
    ].any(columns.containsKey);
    if (missing.isEmpty && hasValues) return;
    throw ImportException(
      'This file is not a Hevy workout export. '
      '${missing.isEmpty ? 'It has no columns for set values.' : 'It has no column "${missing.first}".'}',
    );
  }

  void _read(CsvRecord row) {
    if (row.cells
        .skip(records.first.cells.length)
        .any((c) => c.trim().isNotEmpty)) {
      throw const _BadRow(_extraCells);
    }
    final startText = _cell(row, 'start_time');
    final start = _date(startText);
    if (start == null) {
      throw _BadRow(
        order == null && isAmbiguousDate(startText) ? _openDate : _noStart,
      );
    }
    final exercise = _cell(row, 'exercise_title');
    if (exercise.isEmpty) throw const _BadRow(_noExercise);
    final values = _values(row);
    final type = _setType(row);
    final rpe = _rpe(row);

    // Nothing below throws, so a bad row leaves no trace.
    var title = _cell(row, 'title');
    if (title.isEmpty) title = 'Workout';
    final id = hevyWorkoutId(start, title);
    final workout = workouts[id] ??= _Workout(id, title, start);
    final description = _cell(row, 'description');
    if (description.isNotEmpty) workout.notes ??= description;
    workout.durationS ??= _duration(row, start);

    final superset = _cell(row, 'superset_id');
    final index = int.tryParse(_cell(row, 'set_index'));
    var block = workout.blocks.lastOrNull;
    final last = block?.lastIndex;
    // A lower set number starts a second block of the same exercise.
    if (block == null ||
        block.title != exercise ||
        block.superset != superset ||
        (index != null && last != null && index <= last)) {
      block = _Block(exercise, superset);
      workout.blocks.add(block);
    }
    block.lastIndex = index ?? last;
    final notes = _cell(row, 'exercise_notes');
    if (notes.isNotEmpty) block.notes.add(notes);
    block.sets.add(ImportedSet(type: type, values: values, rpe: rpe));
  }

  ImportedWorkout _build(_Workout workout) => ImportedWorkout(
    id: workout.id,
    title: workout.title,
    notes: workout.notes,
    startedAt: workout.start,
    durationS: workout.durationS ?? 0,
    exercises: [
      for (final block in workout.blocks)
        ImportedExercise(
          title: block.title,
          notes: block.notes.isEmpty ? null : block.notes.join('\n'),
          supersetGroup:
              block.superset.isEmpty
                  ? null
                  : workout.supersets.putIfAbsent(
                    block.superset,
                    () => workout.supersets.length,
                  ),
          sets: block.sets,
        ),
    ],
  );

  String _cell(CsvRecord row, String column) {
    final i = columns[column];
    return i == null || i >= row.cells.length ? '' : row.cells[i].trim();
  }

  DateTime? _date(String text) =>
      dates.putIfAbsent(text, () => parseHevyDate(text, order: order));

  int _duration(CsvRecord row, DateTime start) {
    final text = _cell(row, 'end_time');
    if (text.isEmpty) return 0;
    final seconds = _date(text)?.difference(start).inSeconds;
    if (seconds != null && seconds >= 0) return seconds;
    _count(warnings, _badEnd, row);
    return 0;
  }

  SetValues _values(CsvRecord row) {
    final reps = _number(row, const {'reps': 1});
    if (reps != null && reps != reps.roundToDouble()) {
      throw const _BadRow(_badNumber);
    }
    final values = SetValues(
      weightKg: _number(row, _weightColumns),
      reps: reps?.round(),
      durationS: _number(row, const {'duration_seconds': 1})?.round(),
      distanceM: _number(row, _distanceColumns),
    );
    if (SetField.values.every((f) => (values[f] ?? 0) == 0)) {
      throw const _BadRow(_noValues);
    }
    return values;
  }

  /// The first of [names] with content, times its factor.
  double? _number(CsvRecord row, Map<String, double> names) {
    for (final MapEntry(key: name, value: factor) in names.entries) {
      final text = _cell(row, name);
      if (text.isEmpty) continue;
      final value = parseDecimal(text);
      if (value == null || value > 1e9) throw const _BadRow(_badNumber);
      return value * factor;
    }
    return null;
  }

  SetType _setType(CsvRecord row) {
    final text = _cell(
      row,
      'set_type',
    ).toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    switch (text) {
      case '' || 'normal' || 'working':
        return SetType.normal;
      case 'warmup':
        return SetType.warmup;
      case 'drop' || 'dropset':
        return SetType.drop;
      case 'failure' || 'tofailure':
        return SetType.failure;
      default:
        _count(warnings, _badType, row);
        return SetType.normal;
    }
  }

  double? _rpe(CsvRecord row) {
    final text = _cell(row, 'rpe');
    final value = parseDecimal(text);
    if (text.isEmpty || value == 0) return null;
    if (value != null && value >= 1 && value <= 10) return value;
    _count(warnings, _badRpe, row);
    return null;
  }

  static void _count(
    Map<String, ({int rows, int line})> issues,
    String reason,
    CsvRecord row,
  ) => issues.update(
    reason,
    (i) => (rows: i.rows + 1, line: i.line),
    ifAbsent: () => (rows: 1, line: row.line),
  );

  static List<ImportIssue> _issues(Map<String, ({int rows, int line})> all) => [
    for (final MapEntry(:key, :value) in all.entries)
      ImportIssue(key, rows: value.rows, firstLine: value.line),
  ];
}
