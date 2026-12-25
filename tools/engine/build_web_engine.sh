#!/usr/bin/env bash
# Builds the small, faster engine of the browser version: Godot's own source, plus web.patch, minus
# everything the game does not use (web.py). The result is web.zip, which is kept in the repository, so
# this only has to run again after changing one of those files or the Godot version.
# Takes 5 to 20 minutes and about 8 GB. Needs git, Python 3 and a C++ compiler.
#   tools/engine/build_web_engine.sh [folder to work in]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="${1:-$here/../../build/engine}"
GODOT_COMMIT=6b1d9928daae3867beddb1110a99468b4b09cf34 # 4.8-stable, keep in step with tools/versions.env
EMSCRIPTEN=6.0.12
SCONS=4.9.1
mkdir -p "$work" && cd "$work"

if [ ! -d godot ]; then
  git init -q godot
  git -C godot fetch -q --depth 1 https://github.com/godotengine/godot.git "$GODOT_COMMIT"
  git -C godot checkout -q FETCH_HEAD
fi
git -C godot checkout -q -- drivers main platform
git -C godot apply "$here/web.patch"

[ -d emsdk ] || git clone -q --depth 1 --branch "$EMSCRIPTEN" https://github.com/emscripten-core/emsdk.git
emsdk/emsdk install "$EMSCRIPTEN" > /dev/null
emsdk/emsdk activate "$EMSCRIPTEN" > /dev/null
# shellcheck disable=SC1091
source emsdk/emsdk_env.sh > /dev/null 2>&1

[ -x scons/bin/scons ] || { python3 -m venv scons && scons/bin/pip install -q "scons==$SCONS"; }
(cd godot && ../scons/bin/scons "-j$(nproc)" target=template_release "profile=$here/web.py" progress=no)
cp godot/bin/godot.web.template_release.wasm32.nothreads.zip "$here/web.zip"
ls -l "$here/web.zip"
