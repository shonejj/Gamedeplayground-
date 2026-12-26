#!/usr/bin/env bash
# Everything that must pass before a commit: code style, clean import, play tests. A few minutes.
#   tools/check.sh [name...]   only the play tests whose name contains one of these
#   JOBS=2 tools/check.sh      fewer tests side by side, for a busy computer
#   PART=1/4 tools/check.sh    only the first quarter of the play tests, to share them between computers
set -euo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-.tools/godot}"
[ -x "$GODOT" ] || GODOT="$(command -v godot)"
BIN=""
[ -d .venv/bin ] && BIN=".venv/bin/"
SCENES="mountain feel ice boards legs front soft lift overlap world cosy people air sound"

"${BIN}gdformat" --check game
"${BIN}gdlint" game

# The first import of a fresh copy complains about files it has not converted yet, so do it twice.
"$GODOT" --headless --path game --import > /dev/null 2>&1 || true
log="$("$GODOT" --headless --path game --import 2>&1)"
if grep -E 'ERROR|WARNING' <<< "$log"; then exit 1; fi

# A test that does not load would leave an empty scene running for ever.
for scene in $SCENES; do
  log="$(timeout 60 "$GODOT" --headless --audio-driver Dummy --path game --quit-after 3 "res://tests/${scene}_test.tscn" -- none 2>&1 || true)"
  if grep -A3 -E 'Parse Error|SHADER ERROR' <<< "$log"; then exit 1; fi
done

LOGS="$(mktemp -d)"
export LOGS
trap 'rm -rf "$LOGS"' EXIT

play() { # scene, then the tests to run in it
  local scene=$1 log began=$SECONDS
  log="$(mktemp -p "$LOGS")"
  shift
  timeout "${LIMIT:-600}" "$GODOT" --headless --fixed-fps 60 --audio-driver Dummy --path game "res://tests/${scene}_test.tscn" -- "$@" > "$log" 2>&1 || { cat "$log"; echo "FAILED: $scene $*"; return 1; }
  if grep -E 'SCRIPT ERROR|SHADER ERROR|FAILED' "$log"; then return 1; fi
  echo "$scene $* ($((SECONDS - began)) s): $(grep 'PLAY_TEST' "$log")"
}
export -f play

# The tests do not depend on each other, so a few run side by side. The slow ones come first.
if [ $# -gt 0 ]; then
  for scene in $SCENES; do echo "$scene $*"; done
else
  cat << 'GROUPS'
boards runs_
overlap
lift cars rider way pylons
lift ride_down boarding cabin one_press
mountain run_flag
mountain run_long run_moonlight run_sister
mountain wing lift
mountain world trees people screens flags save
mountain climb bridge physics sound walk skis trick body
feel board_the_g
feel board_the_c touch
feel people_fast people_soft people_stand
feel people_make
feel ways landing late
boards snow_suits turning half grab slides presses every marks choice choose others lifts_take
ice skates_go skis_make skating pirouette jump banks leave puck
ice skaters around
legs
front
world land view
people
air
sound
cosy
soft
play
GROUPS
fi | awk -v part="${PART:-1/1}" 'BEGIN { split(part, p, "/") } NR % p[2] == p[1] % p[2]' | xargs -P "${JOBS:-$(nproc)}" -I{} bash -c 'play {}'
