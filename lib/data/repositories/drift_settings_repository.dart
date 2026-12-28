import 'dart:convert';

import '../../domain/domain.dart';
import '../db/database.dart';

/// Stores one row per setting. Other keys, such as the seed version, stay
/// untouched.
class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  @override
  Future<AppSettings> load() async {
    final rows = await _db.select(_db.settings).get();
    return AppSettings.fromJson({
      for (final row in rows) row.key: _decode(row.value),
    });
  }

  Object? _decode(String value) {
    try {
      return jsonDecode(value);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(AppSettings settings) => _db.batch(
    (batch) => batch.insertAllOnConflictUpdate(_db.settings, [
      for (final MapEntry(:key, :value) in settings.toJson().entries)
        SettingsCompanion.insert(key: key, value: jsonEncode(value)),
    ]),
  );
}
