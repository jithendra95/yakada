# Yakada

Local-only Flutter workout tracker for Android and iOS. No accounts, network calls, or analytics.

- Read `docs/PLAN.md` for the architecture (section 11 lists the code as built) and `docs/FEATURES.md` for behaviour.
- `lib/domain` stays pure Dart. It must not import Flutter or drift. `test/architecture_test.dart` checks the layers.
- `lib/data` implements the repository interfaces. `lib/features/<x>` holds screens and controllers.
- Watch the narrowest state you can in the live logger. A keystroke or timer tick must rebuild only its own cell.
- Store metric units. Convert only at the display edge.
- Run `tool/check.sh` before each commit. Fix analyzer findings instead of ignoring them.
- Add what users notice to `CHANGELOG.md`.

Skills in `.claude/skills`: `verify`, `build-apk`, `change-schema`, `add-exercises`.
