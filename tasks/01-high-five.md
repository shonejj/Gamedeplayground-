# 01 · A high five that really meets, and people with character

**What the player said:** "The high five is not right, not colliding at the right time." "Other people are lifeless, no
character and life in them." The world should feel cosy and friendly, not crowded.

**The good news:** nearly all code is written. It is in `tasks/started/people.patch`. It loads and the older tests pass with it;
the new things themselves have not been looked at or tested.

## What the patch holds

| File | What it does |
|---|---|
| `game/mountain/life/high_five.gd` | The high five. Steps `OFFER → STRIKE → TOUCH → RECOIL`. Both arms reach for one common point that moves along with both people. `palms` are the two hands, `gap` how far they are apart, the signal `clapped` says when |
| `game/mountain/life/scenes.gd` | Small scenes: two friends chatting, building a snowman, throwing snowballs, taking a picture, somebody helped up |
| `game/mountain/people/moves_scenes.gd` | The movements for these scenes, for clapping, and for jumping aside |
| `game/mountain/life/crowd.gd` | Starts a high five, lets people cheer at big jumps, adds a ski school (teacher and five children) |
| `game/mountain/people/crowd.gdshader`, `people.gd` | Heads turn towards the player; two movements melt into each other |
| `tools/world/sound_people.py` | The clap |

## Steps

1. Put it in:
   ```bash
   git apply --3way tasks/started/people.patch
   git status --short
   ```
   It was tried on version 0.4.0 and goes in without a conflict. For a file with `<<<<<<<` marks keep both changes (see README, last table).
2. Make what is made by programs, then import twice:
   ```bash
   .venv/bin/python tools/world/make_sounds.py game/mountain/sound game/assets/sfx
   .tools/godot --headless --path game --import; .tools/godot --headless --path game --import
   .tools/godot --headless --path game res://tests/bake_moves.tscn
   .venv/bin/gdformat game && .venv/bin/gdlint game
   ```
3. The tests there are must still pass:
   ```bash
   tools/test.sh "mountain people" "feel people" "boards others" "ice around"
   ```
4. Write `game/tests/people_test.gd` and `people_test.tscn` (copy `cosy_test.gd` and `.tscn`, change the names; the first
   line is `extends Playing`). Tests to write:
   - `test_palms_meet`: put the player 2 m in front of a standing friendly person (`crowd.nearest_friendly(...)`), start
     `crowd.five.offer(...)`, wait for `clapped`, check `crowd.five.gap < 0.05`. Do it for: standing; walking past; skiing past at
     6 m/s; the other one 0.4 m higher; coming from the left, the right and straight on.
   - `test_no_clap_in_the_air`: when the player turns away or is 5 m off, `clapped` never comes and the other one waves.
   - `test_scenes_have_room`: no two people of `Scenes` nearer than 0.5 m, nobody inside a house (`land.touching`).
   - `test_people_notice`: a jump of more than 1.2 seconds near people makes `crowd.cheer` return more than 0.
   Add the word `people` to `SCENES` in `tools/check.sh` and a line `people` to the list below it.
5. Look at it: copy `game/tests/strip_cosy.gd/.tscn` to `strip_people.gd/.tscn`, with scenes `clap`, `chat`, `snowman`, `fight`,
   `picture`, `help`; then `tools/see.sh strip people strip_people clap chat snowman fight picture help`.
   **Good:** the hands touch in one of the pictures; feet stand still; nobody floats; you can tell what each scene is about.
6. Nobody stands in anybody: `.venv/bin/python tools/world/check_world.py` prints `0 problems`.
7. Speed: `measure.tscn -- cost` (README) before and after: at most 0.1 ms more.
8. Remove the patch file, run `tools/check.sh`, save with `feat: a high five that really meets, and people with little stories`.

## Finished when

`people_test` passes, `tools/check.sh` ends without `FAILED`, the strip shows touching palms, and no more people are on the
mountain than before (numbers in `core/quality.gd`, `PEOPLE`).

## If time is left

The crowd's feet slide a little. `Stride.pose(figure, phase, speed, steep)` in `people/stride.gd` is the player's real walk. Use it for
`"walk"` in `people/moves.gd`, bake the movements again, and give each walker the pace `Stride.rate(speed)`.
