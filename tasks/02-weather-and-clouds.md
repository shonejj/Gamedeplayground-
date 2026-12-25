# 02 · Weather that changes, a sea of clouds, wind you can see

**What the player said:** "Ambience still needs improvement." "Surreal environment." "Feels cosy, not stuttering anywhere."

**Already written:** `tasks/started/air.patch`. It was stopped before it was tested.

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
   In `land/tree.gdshader` and `core/built.gdshader` keep the newer `open * 1.1` line from the game **and** the wind from the patch.
2. No shader error: `tools/test.sh "mountain world" "front"` must not print `SHADER ERROR`.
3. A picture of every mood. `game/tests/look.gd` and `tour.gd` have been prepared in the patch: read how they take a mood
   (`grep -n mood game/tests/look.gd game/tests/tour.gd`), then make one sheet for each mood with the views deck, village, lake and summit.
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
