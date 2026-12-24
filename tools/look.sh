#!/usr/bin/env bash
# Still pictures of the mountain from fixed places, to judge how it looks.
#   tools/look.sh <folder> [view...]          the views in game/tests/look.gd
#   tools/look.sh --play <folder> [scene...]  played scenes from game/tests/tour.gd; ski@6 looks from 6 m away
# RENDERER=forward_plus|mobile|gl_compatibility  SIZE=1280x720
set -euo pipefail
cd "$(dirname "$0")/.."
scene=look
[ "$1" = --play ] && scene=tour && shift
folder=$(realpath -m "$1"); shift
mkdir -p "$folder"
renderer=${RENDERER:-forward_plus}
driver=vulkan
[ "$renderer" = gl_compatibility ] && driver=opengl3
size=${SIZE:-1280x720}
command -v xvfb-run >/dev/null && [ -z "${DISPLAY:-}" ] && screen=(xvfb-run -a -s "-screen 0 ${size}x24") || screen=()
XDG_DATA_HOME=$(mktemp -d) "${screen[@]}" .tools/godot --path game --audio-driver Dummy --fixed-fps 60 \
  --rendering-method "$renderer" --rendering-driver "$driver" --resolution "$size" "res://tests/$scene.tscn" -- "$folder" "$@" 2>&1 |
  grep --line-buffered -vE '^\s+at:|vsync|^Godot Engine|^$|GAME_READY'
