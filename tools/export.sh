#!/usr/bin/env bash
# Build the game. Results land in build/<platform>/.
#   tools/export.sh                 every platform
#   tools/export.sh web linux ...   only some: windows linux macos web android ios
# Android needs the Android SDK, Java 17+ and a signing key: see docs/releasing.md.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-.tools/godot}"
[ -x "$GODOT" ] || GODOT="$(command -v godot)"
[ $# -gt 0 ] || set -- windows linux macos web android ios

"$GODOT" --headless --path game --import > /dev/null 2>&1 || true
for platform in "$@"; do
  case "$platform" in
    windows) preset=Windows file=gamedeplayground.exe ;;
    linux) preset=Linux file=gamedeplayground.x86_64 ;;
    macos) preset=macOS file=gamedeplayground.zip ;;
    web) preset=Web file=index.html ;;
    android) preset=Android file=gamedeplayground.apk ;;
    ios) preset=iOS file=gamedeplayground.zip ;;
    *) echo "Unknown platform: $platform"; exit 1 ;;
  esac
  rm -rf "build/$platform"
  mkdir -p "build/$platform"
  log="build/$platform.log"
  if ! "$GODOT" --headless --path game --export-release "$preset" "../build/$platform/$file" > "$log" 2>&1 \
      || grep -q '^ERROR' "$log" || [ -z "$(ls -A "build/$platform")" ]; then
    echo "FAILED $platform"
    grep -vE '^\s*$|\[ *[0-9]+% \]' "$log" | tail -30
    exit 1
  fi
  echo "built $platform  $(du -sh "build/$platform" | cut -f1)"
done
