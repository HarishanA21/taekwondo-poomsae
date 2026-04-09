#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/deployment/dist"
STAGE_DIR="$DIST_DIR/aggregator_bundle"

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
mkdir -p "$DIST_DIR"

cp -R "$ROOT_DIR/poomsae_ai" "$STAGE_DIR/"
cp "$ROOT_DIR/JETSON_FROM_SCRATCH.md" "$STAGE_DIR/"
cp "$ROOT_DIR/FIREBASE_AI_STRUCTURE.json" "$STAGE_DIR/"
cp "$ROOT_DIR/V2_FRONT_LEFT.md" "$STAGE_DIR/"

tar -C "$DIST_DIR" -czf "$DIST_DIR/aggregator_bundle.tar.gz" "$(basename "$STAGE_DIR")"
echo "Created: $DIST_DIR/aggregator_bundle.tar.gz"
