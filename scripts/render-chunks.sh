#!/usr/bin/env bash
set -Eeuo pipefail

echo "======================================"
echo " REMOTION BIG VIDEO - CHUNK RENDER"
echo "======================================"

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
PROJECT_ROOT="${PROJECT_ROOT:-}"
OUTPUT_DIR="$ROOT/output/chunks"
LOG_DIR="$ROOT/logs"

# Default chunk size: 900 frames (30 seconds at 30 FPS)
CHUNK_SIZE="${CHUNK_SIZE:-900}"

# These values will be supplied by the workflow.
ENTRY_POINT="${ENTRY_POINT:-src/index.ts}"
COMPOSITION_ID="${COMPOSITION_ID:-}"
TOTAL_FRAMES="${TOTAL_FRAMES:-}"

if [ -z "$PROJECT_ROOT" ]; then
  echo "ERROR: PROJECT_ROOT is missing."
  exit 1
fi

if [ -z "$COMPOSITION_ID" ]; then
  echo "ERROR: COMPOSITION_ID is missing."
  exit 1
fi

if ! [[ "$TOTAL_FRAMES" =~ ^[0-9]+$ ]] || [ "$TOTAL_FRAMES" -lt 1 ]; then
  echo "ERROR: TOTAL_FRAMES must be a positive integer."
  exit 1
fi

if ! [[ "$CHUNK_SIZE" =~ ^[0-9]+$ ]] || [ "$CHUNK_SIZE" -lt 5 ]; then
  echo "ERROR: CHUNK_SIZE must be at least 5."
  exit 1
fi

if [ ! -d "$PROJECT_ROOT" ]; then
  echo "ERROR: Project directory not found: $PROJECT_ROOT"
  exit 1
fi

cd "$PROJECT_ROOT"

mkdir -p "$OUTPUT_DIR" "$LOG_DIR"

rm -f "$OUTPUT_DIR"/*.mp4

TOTAL_CHUNKS=$(( (TOTAL_FRAMES + CHUNK_SIZE - 1) / CHUNK_SIZE ))

echo "Project: $PROJECT_ROOT"
echo "Entry point: $ENTRY_POINT"
echo "Composition: $COMPOSITION_ID"
echo "Total frames: $TOTAL_FRAMES"
echo "Chunk size: $CHUNK_SIZE"
echo "Total chunks: $TOTAL_CHUNKS"

INDEX=0
START=0

while [ "$START" -lt "$TOTAL_FRAMES" ]; do

  INDEX=$((INDEX + 1))
  END=$((START + CHUNK_SIZE - 1))

  if [ "$END" -ge "$TOTAL_FRAMES" ]; then
    END=$((TOTAL_FRAMES - 1))
  fi

  CHUNK_NAME=$(printf "chunk_%04d.mp4" "$INDEX")
  CHUNK_PATH="$OUTPUT_DIR/$CHUNK_NAME"
  LOG_PATH="$LOG_DIR/chunk_$(printf '%04d' "$INDEX").log"

  echo "======================================"
  echo "Rendering chunk $INDEX / $TOTAL_CHUNKS"
  echo "Frames: $START - $END"
  echo "======================================"

  if ! npx remotion render \
    "$ENTRY_POINT" \
    "$COMPOSITION_ID" \
    "$CHUNK_PATH" \
    --frames="$START-$END" \
    --gl=swangle \
    --enforce-audio-track \
    2>&1 | tee "$LOG_PATH"; then

    echo "ERROR: Chunk $INDEX failed."
    exit 1
  fi

  if [ ! -s "$CHUNK_PATH" ]; then
    echo "ERROR: Chunk output missing: $CHUNK_PATH"
    exit 1
  fi

  echo "Chunk $INDEX completed successfully."

  START=$((END + 1))

done

echo "======================================"
echo " ALL CHUNKS RENDERED SUCCESSFULLY"
echo "======================================"

echo "TOTAL_CHUNKS=$TOTAL_CHUNKS" >> "$GITHUB_ENV"
