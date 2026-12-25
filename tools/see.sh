#!/usr/bin/env bash
# Pictures of the game on one sheet, to look at. The result is build/see/<name>.jpg
#   tools/see.sh play  <name> scene...   played scenes from game/tests/tour.gd; ski@6 looks from 6 m away
#   tools/see.sh view  <name> view...    fixed places from game/tests/look.gd, or "x,z,h,x2,z2,h2" (eye, then target)
#   tools/see.sh strip <name> file scene...  eight moments of a movement; file: strip, strip_legs, strip_boards, strip_cosy...
# RENDERER=gl_compatibility (browser, fastest) | mobile (phones) | forward_plus (computers, slow without a graphics card)
# SIZE=960x540   T=240 (seconds)
set -uo pipefail
cd "$(dirname "$0")/.."
kind=$1 name=$2
shift 2
out="build/see/$name"
# A name that is not there would only be noticed when the time is up.
check() {
  local file="game/tests/$1.gd" scene
  shift
  for scene in "$@"; do
    grep -q "^func _${scene%%@*}() -> void" "$file" 2> /dev/null && continue
    echo "No scene '$scene' in $file. There are:" $(grep -oP '^func _\K\w+(?=\(\) -> void)' "$file" | grep -vE '^(ready|process|physics_process)$')
    exit 2
  done
}
case $kind in
  play) check tour "$@" ;;
  strip) check "$@" ;;
esac
rm -rf "$out" && mkdir -p "$out"
export RENDERER="${RENDERER:-gl_compatibility}" SIZE="${SIZE:-960x540}"
case $kind in
  play) timeout "${T:-240}" tools/look.sh --play "$out" "$@" > "$out/log.txt" 2>&1 ;;
  view) timeout "${T:-240}" tools/look.sh "$out" "$@" > "$out/log.txt" 2>&1 ;;
  strip)
    file=$1
    shift
    XDG_DATA_HOME="$(mktemp -d)" timeout "${T:-240}" xvfb-run -a .tools/godot --path game --audio-driver Dummy --fixed-fps 60 \
      --rendering-method "$RENDERER" --resolution 480x270 "res://tests/$file.tscn" -- "$(realpath "$out")" "$@" > "$out/log.txt" 2>&1
    ;;
  *) echo "play, view or strip" && exit 2 ;;
esac
[ $? = 124 ] && echo "Ran out of time: fewer scenes, or T=500."
grep -aE "SCRIPT ERROR|SHADER ERROR|Parse Error" "$out/log.txt" | sort | uniq -c | head
grep -a "^No " "$out/log.txt"
if [ $kind = strip ]; then
  montage $(ls "$out"/*_?.png) -tile 8x -geometry 240x320+2+2 "build/see/$name.jpg"
else
  montage "$out"/*.png -tile 2x -geometry +4+4 "build/see/$name.jpg"
fi && echo "build/see/$name.jpg shows: $(ls "$out"/*.png | xargs -n1 basename | sed 's/.png//' | tr '\n' ' ')"
