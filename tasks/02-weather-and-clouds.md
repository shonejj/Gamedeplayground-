# 02 · Weather that changes, a sea of clouds, wind you can see

**What the player said:** "Ambience still needs improvement." "Surreal environment." "Feels cosy, not stuttering anywhere."

**Already written:** `tasks/started/air.patch`. It loads, the older tests pass with it, and the
village already looks lovely in `morning` and `dusk`.

Why it is built like this, with links: [started/findings.md](started/findings.md).

## What the patch holds

| File | What it does |
|---|---|
| `land/mood.gd` | Six moods as lists of colours: morning, day, snowfall, wind, golden, dusk. `Mood.mix(a, b, part)` |
| `land/weather.gd` | `set_mood("dusk")` sets one at once (for pictures and tests), `set_mood("")` lets it go on. A mood stays 75 s and changes in 90 s |
| `land/cloud_sea.gd`, `.gdshader` | Clouds in the valleys with peaks as islands |
| `land/plumes.gd` | Snow blowing off high crests |
| `land/wind.gd`, `wind.gdshaderinc` | One wind for trees, flags and snow. The two files hold the same lines: change both |
| `land/sky.gdshader`, `air.gdshader`, `light.gdshaderinc` | Sky, stars, light on high peaks |
| `tools/world/make_sky.py` | Makes `world/clouds.png` |

## Steps

1. ```bash
   git apply --3way tasks/started/air.patch
   .venv/bin/python tools/world/make_sky.py
   .tools/godot --headless --path game --import; .tools/godot --headless --path game --import
   .venv/bin/gdformat game && .venv/bin/gdlint game
   ```
   It was tried on version 0.4.0 and goes in without a conflict. If task 01 is in as well, there may be one in
   `rider/powder.gd`: keep both changes. In `land/tree.gdshader` and `core/built.gdshader` keep the newer `open * 1.1` line from the game **and** the wind from the patch.
2. No shader error: `tools/test.sh "mountain world" "front"` must not print `SHADER ERROR`.
3. **Known fault, repair it first:** the lake (112 m high) lies inside the sea of clouds, so from above it one sees nothing but one
   colour. Low places where people play must stay free: lower `sea.top` near the lake and the gorge, or let the sea begin only
   beyond the edge of the playable mountain (`Land.HALF` is 2048 m from the middle). Check with
   `MOOD=morning tools/see.sh view lake lake`: you must see the ice and the wood around it.
   A second one: far mountains show a hard horizontal line where the haze begins (top of the picture of the village).
   Then make one sheet for each mood: `MOOD=dusk tools/see.sh view dusk deck village lake far` (also morning, day, snowfall, wind, golden).
   **Look for:** snow is never grey or dirty; bright parts keep their detail; you can always see where you ski; dusk is blue and
   cosy with warm windows, not black; no hard line where a cloud meets the mountain; no big empty grey areas.
   The numbers to change are all in `mood.gd`.
4. The same for `RENDERER=mobile` and one picture with `forward_plus` (slow). Colours must match the browser picture.
5. Fly through the sea of clouds: `game/tests/tour.gd`, scene `glide`, starting 60 m above `weather.sea.top`. Inside, one must see about
   200 m, bright and soft.
6. Tests: write `game/tests/air_test.gd/.tscn` (copy `soft_test`): every mood can be set; `weather.mood` never jumps
   (compare two pictures in a row while it changes: no colour moves by more than 0.02); the wind in `wind.gd` gives the
   same number as `wind.gdshaderinc` (work out three places by hand); a new game starts with `morning`. Add `air` to `tools/check.sh`.
7. Speed in a browser: the sea of clouds takes 5 steps for each point of the picture there. Build the web version, run
   `node tools/web_measure.cjs` before and after. If the picture takes more than 10 % longer, lower `STEPS.gl_compatibility` to 3 and hide the
   sea at quality level 3 (`core/quality.gd`).
8. Remove the patch file, run `tools/check.sh`, save with `feat: slowly changing weather, clouds in the valleys and wind you can see`.

## Not allowed

Turning the sun: the sunlight on the ground is worked out beforehand for one direction (`surface.png`). Change colour and
strength only.
