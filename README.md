# Yakada

Yakada (යකඩ) is the Sinhala word for iron.

A workout tracker for Android and iOS that keeps all data on the phone. It has no account, sync, ads, or network calls.

Android cloud backup is off, so export a backup before you change phones. On iOS, your own iCloud or computer backup can include the app data.

## Features

- **Live logger**: set types, RPE, supersets, previous values, rest timer, warm-up and plate calculators, and a minimised bar.
- **Routines**: folders, rep ranges, drag to reorder, and starter routines.
- **Exercises**: a bundled library, custom exercises, charts, records, and history.
- **History**: workout details, full editing, and a calendar with streaks.
- **Statistics**: sets per muscle, body map, muscle split, main exercises, and monthly reports.
- **Measurements**: body weight and body sizes with charts.
- **Data**: JSON backup and restore, CSV export, and import of workouts from a Hevy CSV export.

## Run

Use the Flutter version that `pubspec.yaml` states.

```bash
flutter pub get
```

```bash
flutter run
```

## Test

| Level | Location | Command |
|---|---|---|
| Architecture | `test/architecture_test.dart` | `tool/check.sh` |
| Unit and repository | `test/domain`, `test/data`, `test/services` | `tool/check.sh` |
| Widget | `test/app`, `test/shared`, `test/features` | `tool/check.sh` |
| Integration | `integration_test` | `flutter test integration_test -d <device>` |

`tool/check.sh` also checks the format and runs `dart analyze`. Add `--fast` to skip the tests, or `--coverage` to write coverage files.

`CONTRIBUTING.md` describes how to make a change.

Measure speed with 1,500 workouts:

```bash
flutter drive --profile --driver=test_driver/integration_test.dart --target=integration_test/performance.dart -d <device>
```

## Build

```bash
flutter build apk --release --target-platform android-arm64
```

The APK is at `build/app/outputs/flutter-apk/app-release.apk`. Without a release key, it uses your local debug key.

### Release from GitHub

A push to `main` or a pull request runs `checks.yml`, which checks the format, analyzes, and tests. The APK is built only when you start the Release workflow by hand.

Set up signing once:

1. Create the repository on GitHub and add it as a remote.
2. Create the key and store it in the GitHub secrets. This needs the `gh` CLI, signed in:

   ```bash
   tool/create_signing_key.sh --upload
   ```

3. Back up `~/.yakada-signing`. Without this key, you cannot update an installed app.

Then release a version from **Actions > Release > Run workflow**, or with:

```bash
gh workflow run release.yml -f version=1.0.0
```

The workflow tests the code and builds a signed APK. It then creates the tag `v1.0.0` and a GitHub release with the APK. Each version must be higher than the last one.

iOS needs a Mac with Xcode and CocoaPods:

```bash
flutter build ipa
```

## Code

- `docs/PLAN.md` describes the architecture.
- `docs/FEATURES.md` describes each screen.
- `.claude/skills` holds the project's Claude skills.

## Licence

Yakada uses the [Apache License 2.0](LICENSE). It comes without warranty, and the authors accept no liability to the extent that the law allows. The Inter font uses the [SIL Open Font License](assets/fonts/OFL.txt).

- The app gives general training information, not medical advice.
- Yakada has no affiliation with Hevy. The name belongs to its owner and appears only to identify the import format.
