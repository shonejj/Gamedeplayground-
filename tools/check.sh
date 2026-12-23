#!/usr/bin/env bash
# Everything that must pass before a commit: code style, clean import, play tests. About 15 seconds.
#   tools/check.sh [test name filter]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-.tools/godot}"
[ -x "$GODOT" ] || GODOT="$(command -v godot)"
BIN=""
[ -d .venv/bin ] && BIN=".venv/bin/"

"${BIN}gdformat" --check game
"${BIN}gdlint" game

# The first import of a fresh copy complains about files it has not converted yet, so do it twice.
"$GODOT" --headless --path game --import > /dev/null 2>&1 || true
log="$("$GODOT" --headless --path game --import 2>&1)"
if grep -E 'ERROR|WARNING' <<< "$log"; then exit 1; fi

log="$("$GODOT" --headless --fixed-fps 60 --audio-driver Dummy --path game res://tests/play_test.tscn -- "${1:-}" 2>&1)" || { echo "$log"; exit 1; }
grep 'PLAY_TEST' <<< "$log"
if grep -E 'SCRIPT ERROR|FAILED' <<< "$log"; then exit 1; fi
