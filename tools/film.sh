#!/usr/bin/env bash
# Film the game: plays scripted scenes (game/tests/film.gd) and joins them into one video with music.
#   tools/film.sh out.mp4             film every scene
#   tools/film.sh out.mp4 ski glide   film only these again and keep the others from build/film
# RENDERER=forward_plus|mobile|gl_compatibility  SIZE=1280x720  FPS=30  JOBS=6 (scenes filmed at the same time)
# Needs xvfb and ffmpeg. Without a graphics card, filming everything takes about ten minutes with
# gl_compatibility and half an hour with forward_plus at 1024x576, 24 pictures a second and JOBS=2.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="$(realpath "${GODOT:-.tools/godot}")"
renderer=${RENDERER:-gl_compatibility} size=${SIZE:-1280x720} fps=${FPS:-30}
driver=vulkan
[ "$renderer" = gl_compatibility ] && driver=opengl3
SCENES=(title gondola summit ski glide landing)
out=$1
shift
[ $# -gt 0 ] || set -- "${SCENES[@]}"
mkdir -p build/film
work="$(realpath build/film)"

film() {
  local scene=$1 log cut
  log="$(xvfb-run -a -s "-screen 0 ${size}x24" "$GODOT" --path game --audio-driver Dummy \
    --rendering-method "$renderer" --rendering-driver "$driver" --resolution "$size" \
    --write-movie "$work/$scene.avi" --fixed-fps "$fps" res://tests/film.tscn -- "$scene" 2>&1)"
  if grep -E 'SCRIPT ERROR' <<< "$log"; then return 1; fi
  cut="$(sed -n 's/^ACTION //p' <<< "$log")"
  ffmpeg -v error -y -i "$work/$scene.avi" -ss "$(awk "BEGIN { print $cut / $fps }")" \
    -c:v libx264 -preset slow -crf 19 -pix_fmt yuv420p -c:a aac -b:a 160k "$work/$scene.mp4"
  rm "$work/$scene.avi"
  echo "filmed $scene"
}

jobs=()
for scene in "$@"; do
  while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-6}" ]; do wait -n || exit 1; done
  film "$scene" & jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job"; done
printf "file '%s.mp4'\n" "${SCENES[@]}" > "$work/list.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$work/list.txt" -i game/assets/music/snow.ogg \
  -filter_complex "[0:a]volume=1.1[a];[1:a]volume=0.8[b];[a][b]amix=duration=first:normalize=0,alimiter=limit=0.89:level=0[m]" \
  -map 0:v -map "[m]" -c:v copy -c:a aac -b:a 160k -movflags +faststart "$out"
echo "wrote $out"
