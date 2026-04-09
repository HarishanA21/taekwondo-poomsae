#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/deployment/dist"

mkdir -p "$DIST_DIR"

bash "$ROOT_DIR/deployment/package_jetson_bundle.sh" front
bash "$ROOT_DIR/deployment/package_jetson_bundle.sh" left
bash "$ROOT_DIR/deployment/package_aggregator_bundle.sh"

cp "$ROOT_DIR/poomsae_ai/configs/v2_front_left.json" "$DIST_DIR/"
cp "$ROOT_DIR/V2_FRONT_LEFT.md" "$DIST_DIR/"

echo "Created v2 deployment assets in: $DIST_DIR"
echo "Files:"
echo "  - $DIST_DIR/front_jetson_bundle.tar.gz"
echo "  - $DIST_DIR/left_jetson_bundle.tar.gz"
echo "  - $DIST_DIR/aggregator_bundle.tar.gz"
echo "  - $DIST_DIR/v2_front_left.json"
echo "  - $DIST_DIR/V2_FRONT_LEFT.md"
