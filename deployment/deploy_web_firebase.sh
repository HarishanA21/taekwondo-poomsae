#!/usr/bin/env bash
set -euo pipefail

PROJECT_ID="${1:-}"

if [[ -z "${PROJECT_ID}" ]]; then
  echo "Usage: bash deployment/deploy_web_firebase.sh <firebase-project-id>"
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEB_DIR="${ROOT_DIR}/poomsae_scoring_web"

cd "${WEB_DIR}"
flutter pub get
flutter build web --release

cd "${ROOT_DIR}"
firebase deploy --project "${PROJECT_ID}" --only hosting

