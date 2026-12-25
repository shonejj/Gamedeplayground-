#!/usr/bin/env bash
# Some play tests, quickly. Each group in quotes runs in its own process, side by side.
#   tools/test.sh "mountain climb" "ice puck"    the scene (without _test), then parts of test names
#   tools/test.sh cosy                           all tests of a scene
# T=300 gives each group more seconds. Prints only failures, errors and totals. Everything: tools/check.sh
set -uo pipefail
cd "$(dirname "$0")/.."
G="${GODOT:-.tools/godot}"
D="$(mktemp -d)"
trap 'rm -rf "$D"' EXIT
i=0
for group in "$@"; do
  i=$((i + 1))
  read -r scene names <<< "$group"
  (
    # shellcheck disable=SC2086
    XDG_DATA_HOME="$D/home$i" timeout "${T:-240}" "$G" --headless --audio-driver Dummy --fixed-fps 60 --path game \
      "res://tests/${scene}_test.tscn" -- $names > "$D/$i.raw" 2>&1
    code=$?
    echo "== $group"
    grep -aE "SCRIPT ERROR|SHADER ERROR|Parse Error|FAILED|PLAY_TEST|^  [a-zA-Z]|at: .*\.gd" "$D/$i.raw" | grep -v "in use at exit" | head -40
    [ $code = 124 ] && echo "FAILED: took longer than ${T:-240} seconds (T=600 gives it more)"
  ) &
done
wait
