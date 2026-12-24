#!/usr/bin/env bash
# Film the game: plays scripted scenes (game/tests/film.gd) and joins them into one video with music.
#   tools/film.sh out.mp4             film every scene
#   tools/film.sh out.mp4 ski glide   film only these again and keep the others from build/film
# Needs xvfb and ffmpeg. Without a graphics card, filming everything takes about ten minutes.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="$(realpath "${GODOT:-.tools/godot}")"
SCENES=(title gondola summit ski glide landing)
out=$1
shift
[ $# -gt 0 ] || set -- "${SCENES[@]}"
mkdir -p build/film
work="$(realpath build/film)"

film() {
  local scene=$1 log cut
  log="$(xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path game --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 1280x720 --write-movie "$work/$scene.avi" --fixed-fps 30 res://tests/film.tscn -- "$scene" 2>&1)"
  if grep -E 'SCRIPT ERROR' <<< "$log"; then return 1; fi
  cut="$(sed -n 's/^ACTION //p' <<< "$log")"
  ffmpeg -v error -y -i "$work/$scene.avi" -ss "$(awk "BEGIN { print $cut / 30 }")" \
    -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -c:a aac -b:a 160k "$work/$scene.mp4"
  rm "$work/$scene.avi"
  echo "filmed $scene"
}

jobs=()
for scene in "$@"; do film "$scene" & jobs+=($!); done
for job in "${jobs[@]}"; do wait "$job"; done
printf "file '%s.mp4'\n" "${SCENES[@]}" > "$work/list.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$work/list.txt" -i game/assets/music/snow.ogg \
  -filter_complex "[0:a]volume=1.1[a];[1:a]volume=0.8[b];[a][b]amix=duration=first:normalize=0[m]" \
  -map 0:v -map "[m]" -c:v copy -c:a aac -b:a 160k -movflags +faststart "$out"
echo "wrote $out"
