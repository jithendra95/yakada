#!/bin/bash
# Creates the Android release key outside the repository and points local builds
# at it. With --upload, also stores the key in this repository's GitHub secrets.
set -euo pipefail
cd "$(dirname "$0")/.."
folder="${YAKADA_KEY_DIR:-$HOME/.yakada-signing}"
key="$folder/release.p12"
password_file="$folder/password.txt"
properties="${YAKADA_KEY_PROPERTIES:-android/key.properties}"
umask 077

if [ ! -e "$key" ]; then
  keytool="${JAVA_HOME:+$JAVA_HOME/bin/}keytool"
  studio="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"
  if [ -z "${JAVA_HOME:-}" ] && [ -x "$studio" ]; then keytool="$studio"; fi
  mkdir -p "$folder"
  openssl rand -hex 24 | tr -d '\n' >"$password_file"
  "$keytool" -genkeypair -storetype PKCS12 -keystore "$key" -alias release \
    -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Yakada" \
    -storepass:file "$password_file" -keypass:file "$password_file"
  echo "Created $key"
else
  echo "Kept the existing key $key"
fi

printf 'storeFile=%s\nstorePassword=%s\n' "$key" "$(cat "$password_file")" >"$properties"
echo "Local release builds now use this key."

if [ "${1:-}" = "--upload" ]; then
  base64 <"$key" | tr -d '\n' | gh secret set ANDROID_KEYSTORE_BASE64
  gh secret set ANDROID_KEYSTORE_PASSWORD <"$password_file"
  echo "Stored both GitHub secrets."
fi
echo "Back up $folder now. Without it, you cannot update an installed app."
