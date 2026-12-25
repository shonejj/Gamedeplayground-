#!/usr/bin/env bash
# Build the game. Results land in build/<platform>/.
#   tools/export.sh                 every platform
#   tools/export.sh web linux ...   only some: windows linux macos web android ios
# Android needs the Android SDK, Java 17+ and a signing key: see docs/releasing.md.
# Windows, Linux and Android come with their shaders translated, so the first start is much quicker. That
# needs Vulkan (a software one will do: mesa-vulkan-drivers) and, without a screen, xvfb.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-.tools/godot}"
[ -x "$GODOT" ] || GODOT="$(command -v godot)"
[ $# -gt 0 ] || set -- windows linux macos web android ios

# What Godot does not do for the web page, see game/mountain/web/page.html.
finish_web() {
  local build small=build/web_pictures
  mkdir -p "$small"
  "$GODOT" --headless --path game --script ../tools/web_pictures.gd -- "../$small" > build/web_pictures.log 2>&1
  for _ in 1 2; do "$GODOT" --headless --path "$small" --import >> build/web_pictures.log 2>&1 || true; done
  python3 tools/web_split.py "$1" "$small"
  rm -f "$1/index.png" "$1/index.offline.html"
  cp game/mountain/web/opening_*.webp "$1/"
  cp "$1/index.144x144.png" "$1/index.icon.png" # the engine puts in a picture twenty times this size
  build="$(cat "$1/index.pck" "$1/index.wasm" "$1/index.js" | sha256sum | cut -c1-12)"
  sed -i.bak "s/BUILD_NUMBER/$build/g" "$1/index.html" && rm "$1/index.html.bak"
  cp game/mountain/web/farewell.js "$1/index.service.worker.js"
  cp game/mountain/web/music.m4a "$1/music.m4a"
  cp game/assets/music/snow.ogg "$1/music.ogg"
}

# Exports with a real renderer, which translates the shaders. On a Linux machine without a screen it
# gets an invisible one. Elsewhere (macOS, Windows) a window opens for a moment.
with_renderer() {
  if [ "$(uname)" = Linux ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    xvfb-run -a -s "-screen 0 640x360x24" "$GODOT" --audio-driver Dummy --rendering-driver vulkan "$@"
  else
    "$GODOT" --audio-driver Dummy "$@"
  fi
}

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
  case "$platform" in
    windows | linux | android) run=with_renderer ;;
    *) run="$GODOT --headless" ;;
  esac
  if ! $run --path game --export-release "$preset" "../build/$platform/$file" > "$log" 2>&1 \
      || grep -q '^ERROR' "$log" || [ -z "$(ls -A "build/$platform")" ]; then
    echo "FAILED $platform"
    grep -vE '^\s*$|\[ *[0-9]+% \]' "$log" | tail -30
    exit 1
  fi
  [ "$platform" = web ] && finish_web build/web
  echo "built $platform  $(du -sh "build/$platform" | cut -f1)"
done
