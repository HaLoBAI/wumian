#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [ -n "${GODOT_BIN:-}" ] && [ -x "${GODOT_BIN}" ]; then
  GODOT="${GODOT_BIN}"
elif [ -x "$(pwd)/../wumian-tools/Godot.app/Contents/MacOS/Godot" ]; then
  GODOT="$(pwd)/../wumian-tools/Godot.app/Contents/MacOS/Godot"
elif [ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]; then
  GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
elif command -v godot >/dev/null 2>&1; then
  GODOT="$(command -v godot)"
else
  echo "Godot 4.7.2-stable not found. Install to /Applications/Godot.app or set GODOT_BIN." >&2
  exit 1
fi

TPL_DIR="$HOME/Library/Application Support/Godot/export_templates/4.7.2.stable"
if [ ! -d "$TPL_DIR" ] || [ -z "$(ls -A "$TPL_DIR" 2>/dev/null || true)" ]; then
  echo "Downloading official Godot 4.7.2-stable cross-platform export templates (1.28 GB, one-time)..."
  mkdir -p "$TPL_DIR"
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  TMP_TPZ="$TMP_DIR/godot_templates.tpz"
  curl -fL --retry 2 -o "$TMP_TPZ" "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
  unzip -q "$TMP_TPZ" -d "$TMP_DIR/tpl"
  mv "$TMP_DIR/tpl"/templates/* "$TPL_DIR"/
fi

mkdir -p build/macOS build/Windows
echo "=== Exporting macOS universal (.app) ==="
"$GODOT" --headless --path "$(pwd)" --export-release "macOS" "build/macOS/Wumian.app"
echo "=== Exporting Windows x86_64 (.exe, embedded .pck) ==="
"$GODOT" --headless --path "$(pwd)" --export-release "Windows Desktop" "build/Windows/Wumian.exe"
echo "=== Done ==="
ls -lh build/macOS build/Windows
