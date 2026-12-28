#!/bin/bash
# Fails unless the APK has a valid signature from a key other than a debug key.
set -euo pipefail
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
if [ -z "${JAVA_HOME:-}" ] && [ -d "$studio" ]; then export JAVA_HOME="$studio"; fi
apksigner=$(find "$sdk/build-tools" -name apksigner -type f | sort -V | tail -1)
certificate=$("$apksigner" verify --print-certs "$1")
# The v2 signature covers META-INF, so its v1 warnings do not matter.
grep -v "^WARNING: META-INF" <<<"$certificate"
if grep -q "CN=Android Debug" <<<"$certificate"; then
  echo "This APK uses a debug key." >&2
  exit 1
fi
