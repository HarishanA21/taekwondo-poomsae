#!/usr/bin/env bash
# Vercel build script for the Flutter web app.
# Vercel's build image has no Flutter SDK, so we fetch it, then build.
set -euo pipefail

if [ -d flutter ]; then
  (cd flutter && git pull --ff-only) || true
else
  git clone https://github.com/flutter/flutter.git -b stable --depth 1
fi

export PATH="$PWD/flutter/bin:$PATH"

flutter --version
flutter config --enable-web
flutter pub get
flutter build web --release
