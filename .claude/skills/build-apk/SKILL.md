---
name: build-apk
description: Build and install the Yakada Android APK. Use when asked for an APK, a release build, or an install on a phone or emulator.
---

1. Run `tool/check.sh`.
2. Raise `version` in `pubspec.yaml` if you will install over an earlier release. Move the **Unreleased** entries in `CHANGELOG.md` to that version.
3. Run `flutter build apk --release --target-platform android-arm64`. This suits nearly all current phones. Drop the flag for a larger universal APK.
4. Find the result at `build/app/outputs/flutter-apk/app-release.apk`.
5. Install with `~/Library/Android/sdk/platform-tools/adb install -r <apk>`.

- `tool/create_signing_key.sh` creates the release key in `~/.yakada-signing`. Without that key, a local build uses the debug key. Never commit a key or print its password.
- Android rejects an update signed with a different key. Changing keys needs an uninstall, which deletes the app data. Export a backup first.
- `tool/verify_apk.sh <apk>` shows the certificate and fails for a debug key.
- GitHub builds an APK only through the manual Release workflow: `gh workflow run release.yml -f version=1.2.0`. It creates the tag itself, so never push version tags by hand.
- `tool/release_version.sh` turns version 1.2.3 into version code 1002003. A local build has version code 1 and cannot install over a release. Pass `--build-number` to raise it.
- Keep the Kotlin, AGP and Gradle versions in `android/`. Older versions do not compile the plugins.
- Test the rest-timer notification in a release build. Code shrinking can break it when debug builds work.
- Gradle uses about 2 GB of disk. Check `df -h .` first.
- iOS needs full Xcode and CocoaPods. Then run `flutter build ipa`.
