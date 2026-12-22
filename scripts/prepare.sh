#!/usr/bin/env bash
set -Eeuo pipefail

echo "======================================"
echo " REMOTION BIG VIDEO - PREPARE"
echo "======================================"

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
UPLOAD_DIR="$ROOT/uploads"
TEMP_DIR="$ROOT/temp"
LOG_DIR="$ROOT/logs"

mkdir -p "$TEMP_DIR" "$LOG_DIR"

if [ ! -d "$UPLOAD_DIR" ]; then
  echo "ERROR: uploads directory not found."
  exit 1
fi

mapfile -d '' ZIP_FILES < <(
  find "$UPLOAD_DIR" -maxdepth 1 -type f -iname "*.zip" -print0
)

if [ "${#ZIP_FILES[@]}" -eq 0 ]; then
  echo "ERROR: No ZIP file found in uploads/."
  exit 1
fi

if [ "${#ZIP_FILES[@]}" -gt 1 ]; then
  echo "ERROR: Upload one ZIP at a time for now."
  exit 1
fi

ZIP="${ZIP_FILES[0]}"
PROJECT_NAME="$(basename "$ZIP" .zip)"
PROJECT_DIR="$TEMP_DIR/project"

rm -rf "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"

echo "ZIP: $ZIP"
echo "Extracting project..."

unzip -q "$ZIP" -d "$PROJECT_DIR"

echo "Searching for package.json..."

mapfile -t PACKAGES < <(
  find "$PROJECT_DIR" \
    -name package.json \
    -not -path "*/node_modules/*"
)

if [ "${#PACKAGES[@]}" -eq 0 ]; then
  echo "ERROR: package.json not found."
  exit 1
fi

if [ "${#PACKAGES[@]}" -gt 1 ]; then
  echo "ERROR: Multiple package.json files found."
  printf '%s\n' "${PACKAGES[@]}"
  exit 1
fi

PACKAGE="${PACKAGES[0]}"
PROJECT_ROOT="$(dirname "$PACKAGE")"

echo "Project root: $PROJECT_ROOT"

node - "$PACKAGE" <<'NODE'
const fs = require("fs");
const file = process.argv[2];
const pkg = JSON.parse(fs.readFileSync(file, "utf8"));

const remotion =
  pkg.dependencies?.remotion ||
  pkg.devDependencies?.remotion;

if (!remotion) {
  console.error("ERROR: Remotion dependency not found.");
  process.exit(1);
}

if (!pkg.scripts?.render) {
  console.error("ERROR: scripts.render not found.");
  process.exit(1);
}

console.log("Remotion:", remotion);
console.log("Render script:", pkg.scripts.render);
NODE

echo "Installing project dependencies..."

cd "$PROJECT_ROOT"

if [ -f package-lock.json ]; then
  npm ci --no-audit --no-fund
else
  npm install --no-audit --no-fund
fi

echo "======================================"
echo " PROJECT PREPARATION COMPLETE"
echo "======================================"

echo "PROJECT_NAME=$PROJECT_NAME" >> "$GITHUB_ENV"
echo "PROJECT_ROOT=$PROJECT_ROOT" >> "$GITHUB_ENV"
