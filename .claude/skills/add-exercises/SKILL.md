---
name: add-exercises
description: Add or edit built-in exercises and starter routines in Yakada. Use when changing assets/data/exercises.json or starter_routines.json.
---

1. Edit `assets/data/exercises.json`. Use a new stable `ex_...` ID. Never rename or reuse an ID, because workout history points to it.
2. Take enum values from `ExerciseType`, `Equipment` and `Muscle` in `lib/domain/`.
3. Set `bw` to true only for moves that lift the full body weight, such as pull-ups and dips.
4. Write 3 to 5 original steps: setup, movement, one cue. Do not copy text from other apps or sites.
5. Raise the root `version`. Existing installs update built-in exercises only when it increases.
6. Add a demo for the ID in `lib/shared/demo/`. Draw it in code like the others. Do not add photos or video without a licence that allows publishing them.
7. Look at it: run `OUT=/tmp/demos ONLY=<id part> flutter test tool/demo_sheet_test.dart` and open the sheets.
8. Run `flutter test test/data test/shared`.
