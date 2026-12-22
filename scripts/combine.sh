
#!/usr/bin/env bash
set -Eeuo pipefail

echo "======================================"
echo " REMOTION BIG VIDEO - COMBINE"
echo "======================================"

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
CHUNK_DIR="$ROOT/output/chunks"
OUTPUT_DIR="$ROOT/output"
FINAL_VIDEO="$OUTPUT_DIR/final.mp4"
CONCAT_LIST="$OUTPUT_DIR/concat-list.txt"
LOG_DIR="$ROOT/logs"

mkdir -p "$OUTPUT_DIR" "$LOG_DIR"

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "ERROR: FFmpeg is not installed."
  exit 1
fi

if [ ! -d "$CHUNK_DIR" ]; then
  echo "ERROR: Chunk directory not found."
  exit 1
fi

shopt -s nullglob
CHUNKS=("$CHUNK_DIR"/chunk_*.mp4)
shopt -u nullglob

if [ "${#CHUNKS[@]}" -eq 0 ]; then
  echo "ERROR: No rendered chunks found."
  exit 1
fi

# Sort chunk files in numerical order.
mapfile -t CHUNKS < <(
  printf '%s\n' "${CHUNKS[@]}" | sort -V
)

echo "Found ${#CHUNKS[@]} chunks."

: > "$CONCAT_LIST"

for CHUNK in "${CHUNKS[@]}"; do
  if [ ! -s "$CHUNK" ]; then
    echo "ERROR: Empty chunk: $CHUNK"
    exit 1
  fi

  echo "file '$CHUNK'" >> "$CONCAT_LIST"
  echo "Added: $(basename "$CHUNK")"
done

echo "Combining chunks..."

if ! ffmpeg -hide_banner -y \
  -f concat \
  -safe 0 \
  -i "$CONCAT_LIST" \
  -c copy \
  -movflags +faststart \
  "$FINAL_VIDEO" \
  2>&1 | tee "$LOG_DIR/combine.log"; then

  echo "ERROR: FFmpeg failed to combine chunks."
  exit 1
fi

if [ ! -s "$FINAL_VIDEO" ]; then
  echo "ERROR: Final video was not created."
  exit 1
fi

echo "======================================"
echo " VIDEO COMBINATION SUCCESSFUL"
echo "======================================"
echo "Final video: $FINAL_VIDEO"
echo "File size: $(du -h "$FINAL_VIDEO" | cut -f1)"
