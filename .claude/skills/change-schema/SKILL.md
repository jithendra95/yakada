---
name: change-schema
description: Change the Yakada drift database schema safely. Use when adding or altering a table, column, index, or view in lib/data/db.
---

Users keep all data on the device, so a bad migration loses their history.

1. Edit `lib/data/db/tables.dart`.
2. Raise `schemaVersion` in `lib/data/db/database.dart` and add an `onUpgrade` step. Never edit an earlier step.
3. Run `dart run build_runner build --delete-conflicting-outputs`. Commit `database.g.dart`.
4. Extend the JSON backup in `lib/data/backup/`. Older backups must still restore.
5. Add a test that opens a database with the old schema, upgrades it, and checks the rows.
6. Run `tool/check.sh`.

- Store kilograms, metres, seconds and UTC milliseconds. Convert only for display.
- Do not `watch()` workout tables for completed data. Watch `historyRevisionProvider`.
- Send every write to completed workouts through `DerivedDataService`, or totals and records go stale.
