#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <front|left>"
  exit 1
fi

VIEW="$1"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/deployment/dist"
STAGE_DIR="$DIST_DIR/${VIEW}_capture_node_bundle"

case "$VIEW" in
  front)
    CONFIG_FILE="capture_node/configs/front_capture.json"
    ;;
  left)
    CONFIG_FILE="capture_node/configs/left_capture.json"
    ;;
  *)
    echo "Unknown view: $VIEW"
    exit 1
    ;;
esac

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
mkdir -p "$DIST_DIR"

cp -R "$ROOT_DIR/capture_node" "$STAGE_DIR/"
cp "$ROOT_DIR/$CONFIG_FILE" "$STAGE_DIR/$CONFIG_FILE"
cp "$ROOT_DIR/REALTIME_V2_PIPELINE.md" "$STAGE_DIR/"
cp "$ROOT_DIR/AWS_NATIVE_FIREBASE.md" "$STAGE_DIR/"

tar -C "$DIST_DIR" -czf "$DIST_DIR/${VIEW}_capture_node_bundle.tar.gz" "$(basename "$STAGE_DIR")"
echo "Created: $DIST_DIR/${VIEW}_capture_node_bundle.tar.gz"
