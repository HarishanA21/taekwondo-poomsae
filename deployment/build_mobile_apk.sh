#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOBILE_DIR="${ROOT_DIR}/poomsae_scoring_mobile"

cd "${MOBILE_DIR}"
flutter pub get
flutter build apk --release

echo "Release APK:"
echo "${MOBILE_DIR}/build/app/outputs/flutter-apk/app-release.apk"

