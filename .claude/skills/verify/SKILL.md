---
name: verify
description: Check the format, run analysis, and run all tests for Yakada. Use after any code change and before every commit.
---

Run `tool/check.sh`. It runs `dart format`, `dart analyze`, and two test groups in parallel, and exits non-zero on any failure.

- `tool/check.sh --fast` skips the tests.
- Fix findings with `dart fix --apply` and `dart format lib test`. Do not add `ignore` comments for them.
- If `test/architecture_test.dart` fails, move the code to the right layer. Do not relax the rule.
- For a quick loop, run one directory: `flutter test test/domain`.
- After a package or asset change, run one directory alone first. Two parallel `flutter test` processes can collide in `build/unit_test_assets`.
- Run the end-to-end tests on a device or emulator: `flutter test integration_test -d <device-id>`.

## Test pyramid

| Layer | Location | Use it for |
|---|---|---|
| Architecture | `test/architecture_test.dart` | Which layers may import each other |
| Domain unit (most tests) | `test/domain` | Rules and calculations. No Flutter, no database |
| Repository | `test/data` | Queries, cascades, derived data, on in-memory drift |
| Controller and widget | `test/features`, `test/app`, `test/shared` | State transitions and the few interactions that need a widget tree |
| Integration (fewest) | `integration_test` | The core journey and restart recovery |

Test each behaviour at the lowest layer that can catch the bug.
