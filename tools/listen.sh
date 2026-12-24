#!/usr/bin/env bash
# Record the sound of short scripted moments (game/tests/listen.gd) and measure it.
#   tools/listen.sh build/listen      writes sound.wav, a picture of every moment and a table
# Needs xvfb and ffmpeg. Nothing is drawn, so it takes about a minute.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="$(realpath "${GODOT:-.tools/godot}")"
mkdir -p "$1"
out="$(realpath "$1")"
log="$(xvfb-run -a -s "-screen 0 160x90x24" "$GODOT" --path game --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 160x90 --write-movie "$out/sound.avi" --fixed-fps 30 res://tests/listen.tscn 2>&1)"
if grep -E -A2 'SCRIPT ERROR|Parse Error' <<< "$log"; then exit 1; fi
sed -n 's/^LISTEN //p' <<< "$log" > "$out/moments.txt"
ffmpeg -v error -y -i "$out/sound.avi" -vn "$out/sound.wav"
rm "$out/sound.avi"
.venv/bin/python tools/world/measure_sounds.py "$out"
