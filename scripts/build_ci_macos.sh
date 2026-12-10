#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
environment="${1:-prod}"
case "$environment" in
  dev|prod) ;;
  *) echo 'Expected dev or prod' >&2; exit 2 ;;
esac

# Навчальний артефакт без Apple-сертифіката та нотаризації.
# FLUTTER_XCODE_* Flutter передає як налаштування xcodebuild.
export FLUTTER_XCODE_CODE_SIGNING_ALLOWED=NO
export FLUTTER_XCODE_CODE_SIGNING_REQUIRED=NO
export FLUTTER_XCODE_CODE_SIGN_IDENTITY=''
export FLUTTER_XCODE_DEVELOPMENT_TEAM=''
export FLUTTER_XCODE_SKIP_CRASHLYTICS_UPLOAD=YES
flutter build macos --release --dart-define-from-file="config/$environment.json"
mkdir -p build/artifacts
ditto -c -k --sequesterRsrc --keepParent \
  build/macos/Build/Products/Release/cyclist_diary.app \
  "build/artifacts/cyclist_diary-macos-$environment.zip"
