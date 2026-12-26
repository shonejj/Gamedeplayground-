#!/usr/bin/env bash
# Rebuild every generated asset (models, sprites, textures, sounds). Run after changing a recipe.
set -euo pipefail
cd "$(dirname "$0")/.."
PY="${PYTHON:-.venv/bin/python}"
[ -x "$PY" ] || PY="$(command -v python3)"
MODELS=tools/sprites/models

sheet() { # model output [options]
  local model=$1 out=$2
  shift 2
  "$PY" tools/sprites/render_sprites.py "art/models/$model.glb" "game/assets/sprites/$out" "$@" | tail -1
}

# The mountain: land, surfaces, rocks, buildings, trees, people, sounds, touch buttons. About five minutes.
make() { "$PY" "tools/world/make_$1.py" "${@:2}" > /dev/null; }
PEOPLE="${MPFB:-$HOME/makehumancommunity/mpfb2}"
make world & jobs=($!)
(make surfaces && make sky && make materials && make cliffs && make kit && make trees) & jobs+=($!)
for job in "${jobs[@]}"; do wait "$job"; done
if [ -d "$PEOPLE" ]; then
  make people "$PEOPLE"
else
  echo "kept the people as they are: to rebuild them, git clone https://github.com/makehumancommunity/mpfb2 $PEOPLE"
fi
make sounds game/mountain/sound game/assets/sfx
"$PY" tools/world/make_icons.py game/mountain/ui
"$PY" tools/world/make_app_icon.py game/mountain/ui/app_icon.png

# The earlier role-playing prototype.
"$PY" $MODELS/hero.py art/models/hero.glb > /dev/null
"$PY" $MODELS/slime.py art/models > /dev/null
"$PY" $MODELS/props.py art/models > /dev/null

SLIME=(--anim idle:4 --anim walk:6 --anim windup:2:once --anim attack:3:once)
sheet hero hero --anim idle:4 --anim walk:8 --anim jump:2:once --anim attack:4:once
sheet slime slime --size 48 "${SLIME[@]}"
sheet slime_king slime_king --size 96 --scale 2.1 "${SLIME[@]}"
sheet elder elder --anim idle:4
sheet tree tree --size 112 --anim idle:1
sheet bush bush --size 48 --anim idle:1
sheet campfire campfire --size 64 --anim idle:6
sheet beacon beacon --size 80 --anim idle:6
sheet tower tower --size 80 --anim idle:4 --anim attack:3:once

if command -v fluidsynth > /dev/null; then
  "$PY" tools/music/make_music.py game/assets/music
else
  echo "skipped music: install fluidsynth and fluid-soundfont-gm, or use the Docker toolbox"
fi
"$PY" tools/textures/make_tiles.py game/assets/textures
(cd tools/sfx && { [ -d node_modules ] || npm ci --silent; } && npm run -s build)
