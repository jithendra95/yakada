# Contributing

Yakada stays local: no accounts, network calls, or analytics. Open an issue before you start a large change.

Your contribution falls under the [Apache License 2.0](LICENSE), as section 5 of the licence states. Submit only work that you have the right to license. Do not copy text, images, or data from other apps.

## Set up

1. Install the Flutter version that `pubspec.yaml` states.
2. Run `flutter pub get`.
3. Optional: run `tool/install_hooks.sh`. It adds a pre-commit hook that checks the format and runs the analyzer.

## Make a change

1. Read `docs/PLAN.md` for the architecture and `docs/FEATURES.md` for the behaviour.
2. Add a test at the lowest layer that can catch the bug.
3. Add a line to **Unreleased** in `CHANGELOG.md` if users notice the change.
4. Commit on a topic branch and run `tool/pr_gate.sh`. It checks the branch and runs `tool/check.sh`, which CI also runs.
5. Open a pull request against `main`. It needs a passing `test` check and a passing `review` status, which a maintainer sets.

`dart fix --apply` repairs many analyzer findings. Fix a finding instead of ignoring it.

After you edit `lib/data/db`, run `dart run build_runner build --delete-conflicting-outputs` and commit the result.

## Update packages

- Dependabot opens one grouped pull request a month for each ecosystem.
- CI does not compile Android or iOS. Build an APK before you merge an update of a plugin or of Gradle.
- To change the Flutter version, edit `flutter` in `pubspec.yaml`. CI reads it from there.
