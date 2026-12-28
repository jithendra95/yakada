import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../core/clock.dart';
import '../../domain/domain.dart';
import '../db/database.dart';
import '../derived/derived_data_service.dart';
import 'mappers.dart';

class DriftMeasurementRepository implements MeasurementRepository {
  DriftMeasurementRepository(
    this._db, {
    required DerivedDataService derived,
    required void Function() onHistoryChanged,
    Clock clock = DateTime.now,
  }) : _derived = derived,
       _onHistoryChanged = onHistoryChanged,
       _clock = clock;

  final AppDatabase _db;
  final DerivedDataService _derived;
  final void Function() _onHistoryChanged;
  final Clock _clock;

  @override
  Stream<List<MeasurementEntry>> watchAll() {
    final query = _db.select(_db.measurements).join([
      leftOuterJoin(
        _db.measurementValues,
        _db.measurementValues.day.equalsExp(_db.measurements.day),
      ),
    ])..orderBy([OrderingTerm.desc(_db.measurements.day)]);
    return query.watch().map(_entries);
  }

  List<MeasurementEntry> _entries(List<TypedResult> rows) {
    final byDay = rows.groupListsBy((r) => r.readTable(_db.measurements).day);
    return [
      for (final group in byDay.values)
        _entry(group.first.readTable(_db.measurements), [
          for (final row in group)
            if (row.readTableOrNull(_db.measurementValues) case final v?) v,
        ]),
    ];
  }

  MeasurementEntry _entry(
    MeasurementRow row,
    List<MeasurementValueRow> values,
  ) => MeasurementEntry(
    day: row.day,
    note: row.note,
    photoPath: row.photoPath,
    values: {for (final v in values) v.metric: v.value},
  );

  @override
  Future<MeasurementEntry?> getDay(int day) async {
    final row =
        await (_db.select(_db.measurements)
          ..where((t) => t.day.equals(day))).getSingleOrNull();
    if (row == null) return null;
    final values =
        await (_db.select(_db.measurementValues)
          ..where((t) => t.day.equals(day))).get();
    return _entry(row, values);
  }

  @override
  Future<void> save(MeasurementEntry entry) =>
      _withBodyWeightUpdate(entry.day, () async {
        await _db
            .into(_db.measurements)
            .insertOnConflictUpdate(
              MeasurementsCompanion.insert(
                day: Value(entry.day),
                note: Value(entry.note),
                photoPath: Value(entry.photoPath),
                updatedAt: toMillis(_clock()),
              ),
            );
        await (_db.delete(_db.measurementValues)
          ..where((t) => t.day.equals(entry.day))).go();
        await _db.batch(
          (batch) => batch.insertAll(_db.measurementValues, [
            for (final MapEntry(:key, :value) in entry.values.entries)
              MeasurementValuesCompanion.insert(
                day: entry.day,
                metric: key,
                value: value,
              ),
          ]),
        );
      });

  @override
  Future<void> delete(int day) => _withBodyWeightUpdate(
    day,
    () => (_db.delete(_db.measurements)..where((t) => t.day.equals(day))).go(),
  );

  @override
  Future<double?> bodyWeightOn(int day) => loadBodyWeightOn(_db, day);

  /// Runs [write], then recomputes the workouts whose body weight changed: from
  /// [day] until the day before the next body-weight entry.
  Future<void> _withBodyWeightUpdate(
    int day,
    Future<void> Function() write,
  ) async {
    final changed = await _db.transaction(() async {
      final before = await bodyWeightOn(day);
      await write();
      if (await bodyWeightOn(day) == before) return false;

      final values = _db.measurementValues;
      final next =
          await (_db.select(values)
                ..where(
                  (t) =>
                      t.metric.equalsValue(BodyMetric.bodyWeight) &
                      t.day.isBiggerThanValue(day),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.day)])
                ..limit(1))
              .getSingleOrNull();
      final affected =
          await (_db.select(_db.workouts)..where((t) {
            final from =
                t.status.equals(statusCompleted) &
                t.day.isBiggerOrEqualValue(day);
            return next == null
                ? from
                : from & t.day.isSmallerThanValue(next.day);
          })).get();
      if (affected.isEmpty) return false;
      await _derived.recomputeWorkouts({for (final w in affected) w.id});
      return true;
    });
    if (changed) _onHistoryChanged();
  }
}
