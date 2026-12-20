#!/usr/bin/env bash
# Generates the Android and web platform folders around lib/, then applies medfolio's
# name, icon, permissions and release signing. Run from the repo root: bash tool/setup_platforms.sh
set -euo pipefail
cd "$(dirname "$0")/.."

flutter create --project-name medfolio --org com.m4roon3d --platforms android,web .
# flutter create adds a counter-app test that doesn't apply to this app
if grep -q 'MyApp' test/widget_test.dart 2>/dev/null; then rm test/widget_test.dart; fi
flutter pub get
dart run flutter_launcher_icons

MANIFEST=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$MANIFEST" || \
  perl -0pi -e 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$MANIFEST"
perl -0pi -e 's#android:label="medfolio"#android:label="medfolio"#' "$MANIFEST"

python3 tool/patch_platforms.py
echo "Platform files ready."
