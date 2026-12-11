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

if [ ! -f "assets/models/boss-zhang.glb" ]; then
  echo "Missing assets/. Download wumian-assets-v1.zip from Google Drive and extract it into $(pwd)." >&2
  exit 1
fi

exec "$GODOT" --path "$(pwd)" "$@"
