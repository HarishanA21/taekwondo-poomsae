#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <front|back|left|right>"
  exit 1
fi

VIEW="$1"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/deployment/dist"
STAGE_DIR="$DIST_DIR/${VIEW}_jetson_bundle"

case "$VIEW" in
  front)
    MODEL_DIR="models/Front_View/models"
    MODEL_FILE="Front_View_Model.h5"
    LABEL_FILE="Front_View_Label.json"
    CONFIG_FILE="jetson_edge/configs/front_view.json"
    ;;
  back)
    MODEL_DIR="models/Back_View/models"
    MODEL_FILE="Back_View_Model.h5"
    LABEL_FILE="Back_View_Label.json"
    CONFIG_FILE="jetson_edge/configs/back_view.json"
    ;;
  left)
    MODEL_DIR="models/Left_View/models"
    MODEL_FILE="Left_View_Model.h5"
    LABEL_FILE="Left_View_Label.json"
    CONFIG_FILE="jetson_edge/configs/left_view.json"
    ;;
  right)
    MODEL_DIR="models/Right_View/models"
    MODEL_FILE="Right_View_Model.h5"
    LABEL_FILE="Right_View_Label.json"
    CONFIG_FILE="jetson_edge/configs/right_view.json"
    ;;
  *)
    echo "Unknown view: $VIEW"
    exit 1
    ;;
esac

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"
mkdir -p "$DIST_DIR"

cp -R "$ROOT_DIR/jetson_edge" "$STAGE_DIR/"
mkdir -p "$STAGE_DIR/$MODEL_DIR"
cp "$ROOT_DIR/$MODEL_DIR/$MODEL_FILE" "$STAGE_DIR/$MODEL_DIR/"
cp "$ROOT_DIR/$MODEL_DIR/$LABEL_FILE" "$STAGE_DIR/$MODEL_DIR/"
cp "$ROOT_DIR/$CONFIG_FILE" "$STAGE_DIR/$CONFIG_FILE"
cp "$ROOT_DIR/JETSON_FROM_SCRATCH.md" "$STAGE_DIR/"
cp "$ROOT_DIR/V2_FRONT_LEFT.md" "$STAGE_DIR/"

tar -C "$DIST_DIR" -czf "$DIST_DIR/${VIEW}_jetson_bundle.tar.gz" "$(basename "$STAGE_DIR")"
echo "Created: $DIST_DIR/${VIEW}_jetson_bundle.tar.gz"
