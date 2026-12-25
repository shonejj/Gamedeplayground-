#!/usr/bin/env bash
# Everything that must pass before a commit: code style, clean import, play tests. About a minute.
#   tools/check.sh [name...]   only the play tests whose name contains one of these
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

# A test that does not load would leave an empty scene running for ever.
for scene in mountain_test feel_test ice_test boards_test cosy_test legs_test; do
  log="$(timeout 60 "$GODOT" --headless --audio-driver Dummy --path game --quit-after 3 "res://tests/$scene.tscn" -- none 2>&1 || true)"
  if grep -A3 'Parse Error' <<< "$log"; then exit 1; fi
done

logs="$(mktemp -d)"
trap 'rm -rf "$logs"' EXIT

play() { # scene, then the tests to run in it
  local scene=$1 log
  log="$(mktemp -p "$logs")"
  shift
  timeout 300 "$GODOT" --headless --fixed-fps 60 --audio-driver Dummy --path game "res://tests/$scene.tscn" -- "$@" > "$log" 2>&1 || { cat "$log"; return 1; }
  if grep -E 'SCRIPT ERROR|FAILED' "$log"; then return 1; fi
  grep 'PLAY_TEST' "$log"
}

if [ $# -gt 0 ]; then
  play mountain_test "$@"
  play feel_test "$@"
  play ice_test "$@"
  play cosy_test "$@"
  play boards_test "$@"
  play legs_test "$@"
  exit
fi
# The tests do not depend on each other, so they run side by side.
jobs=()
play mountain_test world trees people screens flags save run_sister & jobs+=($!)
play mountain_test climb bridge physics sound walk skis run_flag & jobs+=($!)
play mountain_test run_long run_moonlight trick body & jobs+=($!)
play mountain_test wing lift & jobs+=($!)
play play_test & jobs+=($!)
play feel_test board_the_g & jobs+=($!)
play feel_test board_the_c touch & jobs+=($!)
play feel_test people_fast people_soft people_stand & jobs+=($!)
play feel_test people_make & jobs+=($!)
play ice_test skates_go skis_make skating pirouette jump banks leave puck & jobs+=($!)
play ice_test skaters around & jobs+=($!)
play boards_test runs_ & jobs+=($!)
play boards_test snow_suits turning half grab slides presses every marks choice choose others & jobs+=($!)
play legs_test & jobs+=($!)
play cosy_test rest hot snowballs & jobs+=($!)
play cosy_test bell every things_stand & jobs+=($!)
failed=0
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
exit $failed
