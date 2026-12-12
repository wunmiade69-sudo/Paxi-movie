#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v flutter >/dev/null 2>&1 || {
  echo "Flutter SDK is required. Install Flutter 3.50.x or newer, then rerun this script." >&2
  exit 1
}
command -v python3 >/dev/null 2>&1 || {
  echo "Python 3 is required to apply the Android secure-storage defaults." >&2
  exit 1
}

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

flutter create \
  --project-name movieplayer \
  --org com.paxi \
  --platforms android,ios \
  --no-pub \
  "$TEMP_DIR/movieplayer"

# flutter_secure_storage 11.x requires Android API 23+, and the Flutter 3.50
# baseline is API 24+. Keep the generated project at API 24.
ANDROID_GRADLE="$TEMP_DIR/movieplayer/android/app/build.gradle.kts"
ANDROID_GRADLE_GROOVY="$TEMP_DIR/movieplayer/android/app/build.gradle"
if [[ -f "$ANDROID_GRADLE" ]]; then
  sed -i -E 's/minSdk[[:space:]]*=[[:space:]]*flutter\.minSdkVersion/minSdk = 24/' "$ANDROID_GRADLE"
  ACTIVE_ANDROID_GRADLE="$ANDROID_GRADLE"
elif [[ -f "$ANDROID_GRADLE_GROOVY" ]]; then
  sed -i -E 's/minSdkVersion[[:space:]]+flutter\.minSdkVersion/minSdkVersion 24/' "$ANDROID_GRADLE_GROOVY"
  ACTIVE_ANDROID_GRADLE="$ANDROID_GRADLE_GROOVY"
else
  echo "Generated Android Gradle file was not found." >&2
  exit 1
fi
if grep -Eq 'minSdk[[:space:]]*=[[:space:]]*flutter\.minSdkVersion|minSdkVersion[[:space:]]+flutter\.minSdkVersion' "$ACTIVE_ANDROID_GRADLE"; then
  echo "Could not enforce Android minSdk 24 in the generated Gradle file." >&2
  exit 1
fi

# Prevent Android backup/restore from copying encrypted secure-storage data
# without the original Android Keystore key.
ANDROID_MANIFEST="$TEMP_DIR/movieplayer/android/app/src/main/AndroidManifest.xml"
python3 - "$ANDROID_MANIFEST" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
source = path.read_text()
if '<application' not in source:
    raise SystemExit('Generated Android manifest has no application element.')
if 'android:allowBackup=' not in source:
    source = source.replace('<application', '<application android:allowBackup="false"', 1)
path.write_text(source)
PY

cp -R "$TEMP_DIR/movieplayer/android" "$ROOT/android"
cp -R "$TEMP_DIR/movieplayer/ios" "$ROOT/ios"

echo "Android/iOS platform shells generated."
echo "Android minSdk is 24 and Android backup is disabled for secure-storage safety."
echo "Confirm identifiers and add the paxi-movie deep-link scheme before release."
echo "Expected applicationId / bundle identifier: com.paxi.movieplayer"
