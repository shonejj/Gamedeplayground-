#!/usr/bin/env bash
# Install the pinned Godot editor and (optionally) export templates on Linux, checking both downloads.
#   tools/install_godot.sh <folder> [--templates]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/versions.env"
DEST="${1:?usage: install_godot.sh <folder> [--templates]}"
BASE="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fetch() { # url sha512 output
  curl -fsSL --retry 4 -o "$3" "$1"
  echo "$2  $3" | sha512sum -c --quiet
}

mkdir -p "$DEST"
if [ "$("$DEST/godot" --version 2>/dev/null | cut -d. -f1-3)" != "${GODOT_VERSION}.stable" ]; then
  name="Godot_v${GODOT_VERSION}-stable_linux.x86_64"
  fetch "$BASE/$name.zip" "$GODOT_LINUX_SHA512" "$TMP/godot.zip"
  unzip -q "$TMP/godot.zip" -d "$TMP"
  install -m 755 "$TMP/$name" "$DEST/godot"
fi

TEMPLATES="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"
if [ "${2:-}" = "--templates" ] && [ ! -f "$TEMPLATES/version.txt" ]; then
  fetch "$BASE/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" "$GODOT_TEMPLATES_SHA512" "$TMP/t.tpz"
  mkdir -p "$TEMPLATES"
  # Skip templates for platforms this game does not ship on.
  unzip -q "$TMP/t.tpz" -d "$TMP" -x '*visionos*' '*x86_32*' '*arm32*'
  mv "$TMP"/templates/* "$TEMPLATES/"
fi
"$DEST/godot" --version
