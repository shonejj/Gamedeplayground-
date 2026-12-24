#!/usr/bin/env bash
# Still pictures of the mountain from fixed places, to judge how it looks.
#   tools/look.sh <folder> [view...]        RENDERER=forward_plus|mobile|gl_compatibility  SIZE=1280x720
set -euo pipefail
cd "$(dirname "$0")/.."
folder=$(realpath -m "$1"); shift
mkdir -p "$folder"
renderer=${RENDERER:-forward_plus}
driver=vulkan
[ "$renderer" = gl_compatibility ] && driver=opengl3
size=${SIZE:-1280x720}
command -v xvfb-run >/dev/null && [ -z "${DISPLAY:-}" ] && screen=(xvfb-run -a -s "-screen 0 ${size}x24") || screen=()
XDG_DATA_HOME=$(mktemp -d) "${screen[@]}" .tools/godot --path game --audio-driver Dummy --fixed-fps 60 \
  --rendering-method "$renderer" --rendering-driver "$driver" --resolution "$size" res://tests/look.tscn -- "$folder" "$@" 2>&1 |
  grep -vE '^\s+at:|vsync|^Godot Engine|^$|GAME_READY'
