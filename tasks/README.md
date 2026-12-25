# Work list for Powderwing

This folder is for whoever works on the game next, a person or a small AI model. Everything needed is written down
here. **One task at a time.** Each task has its own page with exact steps, commands and checks.

## How to start (copy this to the AI)

> Read `tasks/README.md` completely. Then do `tasks/01-high-five.md`, step by step, and nothing else. Run every
> command exactly as written and show me its last lines. If a check fails, use the table "When something goes wrong".
> If it still fails after three tries, stop, undo your last step with `git restore .`, and tell me what failed.
> Do not start other agents. Do not publish anything until I say so.

For the next task, use the same text with the next file name. A new chat for each task keeps it cheap.

## The tasks, in the best order

| Page | What the player gets | Already written |
|---|---|---|
| [01-high-five.md](01-high-five.md) | Hands that really meet, people who notice you, six little scenes | about 90 %, needs joining and testing |
| [02-weather-and-clouds.md](02-weather-and-clouds.md) | Weather that changes slowly, a sea of clouds in the valleys, wind you can see | about 80 %, needs joining and testing |
| [03-sound.md](03-sound.md) | Every place sounds different | nothing yet |
| [04-trees.md](04-trees.md) | Better trees that do not change colour when you come closer | nothing yet |
| [05-rock-and-runs.md](05-rock-and-runs.md) | Rock with layers and ledges, ski runs you can see from far away | nothing yet |
| [06-small-fixes.md](06-small-fixes.md) | Known small faults, each one a short job | list |
| [07-dog-and-animals.md](07-dog-and-animals.md) | A dog that comes along, birds, a hare | nothing yet |
| [08-release.md](08-release.md) | How to publish a new version | works |

## Rules that are never broken

1. **Never** skip, delete or weaken a test to make it pass. Fix the game. If a test is really wrong, say so and stop.
2. **Never** change a file in `game/mountain/world/` by hand. Programs in `tools/world/` make them.
3. **Never** write a version number or edit `CHANGELOG.md`. The release does it.
4. **Never** force-push, and never push to `main` unless the task page says so.
5. No passwords, keys, e-mail addresses or names of AI models in any file.
6. Do not add things nobody asked for. No extra text on the screen, no crowds, no yellow camp fires as checkpoints.
7. Look at the pictures you make. A test that passes is not yet a thing that looks good.

## Set up a new computer or cloud session (once, about 5 minutes)

```bash
sudo apt-get install -y curl unzip xvfb imagemagick mesa-vulkan-drivers libgl1-mesa-dri   # leave out sudo when you are root
tools/setup.sh
.tools/godot --headless --path game --import     # run it twice, the first time prints errors
```

It worked when `tools/test.sh "mountain save"` prints `PLAY_TEST OK`.

## Commands for every day

| I want to... | Command |
|---|---|
| Run some tests | `tools/test.sh "mountain climb" "ice puck"` (scene, then part of a test's name) |
| Run all tests | `tools/check.sh` (15 to 40 minutes), a quarter of them: `PART=1/4 tools/check.sh` |
| Format the code | `.venv/bin/gdformat game && .venv/bin/gdlint game` |
| Take pictures of played scenes | `tools/see.sh play name deck village ski@6` → look at `build/see/name.jpg` |
| Take a picture of a place | `tools/see.sh view name "0,-600,30,0,0,0"` (eye: east, south, metres above ground, then what it looks at) |
| See a movement in eight moments | `tools/see.sh strip name strip_legs walk_side rock` (what there is: `grep "^func _" game/tests/strip_legs.gd`) |
| Take in new models, pictures, sounds | `.tools/godot --headless --path game --import` |
| Make the models again | `.venv/bin/python tools/world/make_kit.py` (40 seconds) |
| Make the mountain again | `.venv/bin/python tools/world/make_world.py` (3 minutes) |
| Make the sounds again | `.venv/bin/python tools/world/make_sounds.py game/mountain/sound game/assets/sfx` |
| Make the crowd's movements again | `.tools/godot --headless --path game res://tests/bake_moves.tscn` (after any change in `people/moves*.gd`, `people/figure.gd`, `people/stride.gd`) |
| Does anything stand inside something else? | `.venv/bin/python tools/world/check_world.py` (3 minutes) |
| Does it shake? | `.tools/godot --headless --audio-driver Dummy --fixed-fps 144 --path game res://tests/measure.tscn -- smooth` |
| How much time do scripts take? | the same with `--fixed-fps 60` and `-- cost` |
| Build the browser version | `tools/setup.sh --templates` once, then `tools/export.sh web` |
| Test it in a browser | `npm install --no-save playwright && npx playwright install chromium && xvfb-run -a node tools/web_test.cjs build/web build/shots` |

There is no graphics card in a cloud session: pictures are slow. `RENDERER=gl_compatibility` (the browser look) is the
quickest and the normal choice of `see.sh`. Use `RENDERER=mobile` or `forward_plus` with one scene at a time and `T=500`.

## Save your work

Branch: the one you were told to use. After each step that works:

```bash
.venv/bin/gdformat game && .venv/bin/gdlint game
git add -A
git commit -m "feat: people clap your hand when you pass"
git push -u origin HEAD
```

The first word decides where the line goes in the changelog players read: `feat:` new, `fix:` repaired, `perf:` faster,
`docs:` guides, `chore:` everything players do not care about. Write the rest in words a child understands.
GitHub then runs all tests and three browsers by itself (page **Actions**, workflow **Checks**).

## How the game is built (read this once)

- `docs/project-layout.md` says what is where. `docs/design/systems.md` says how it plays.
- There are no physics bodies. The ground answers "how high is it here?": `land.height_at(x, z)`, `land.floor_at(position)`
  (also decks and bridges), `land.normal_at(x, z, width)`, `land.touching(position, width)` (walls, trees, people's things).
- Movement runs in `_physics_process`, 60 times a second. **Everything is drawn in between** in `_process`, with
  `Engine.get_physics_interpolation_fraction()`. Whatever moves only in `_physics_process` stutters on fast screens.
  Example to copy: `places/bridge.gd`.
- Models: a function with `@model("name")` in `tools/world/kit_*.py`. In the game: `Kit.put(self, "name")` for one,
  `Kit.many` or `Kit.scatter` for lots of them.
- Sounds: a function in `tools/world/sound_*.py`. In the game: `Soundscape.hit("name", place, how_loud)`.
- Positions come from `Land.places` (made by `make_world.py`): `Land.places.pads.village`, `.flags`, `.houses`, `.runs`, `.lifts`.
  Never write fixed coordinates: the mountain changes.
- The crowd plays baked movements (`people/moves.gd` → `world/moves.bin`). The player's body is worked out live:
  `rider/body.gd` with `gait.gd` (on foot), `ascent.gd` (climbing), `ride_poses.gd` (boards), `pastime_poses.gd` (resting).
- One project, three ways to draw: `forward_plus` (computers), `mobile` (phones), `gl_compatibility` (browsers, WebGL 2,
  no threads). A picture must look right in all three. The browser cannot do volumetric fog or read the depth easily.

## Rules for code (the check stops at every one of them)

Types everywhere. Lines up to 100 letters, files up to 1000 lines, at most 6 `return` in a function. No name ends with `_`.
In a file: signals, enums, constants, exported variables, variables, private variables, functions. A shader must not use `AO`,
`ALBEDO` and so on in `light()` unless Godot allows it: hand the value over with a `varying`.
Nothing expensive in `_process`: no `find_children`, no new big arrays, no loops over long lists.

## When something goes wrong

| You see | Do this |
|---|---|
| `Parse Error` or `Identifier not declared` | A new `class_name` is not known yet: run the import twice |
| `UNSAFE...`, `UNTYPED...` as errors | Warnings count as errors here: write the type (`var a: float = ...`) |
| `max-file-lines` | Move a part into its own class, like `rider/passenger.gd` out of `rider/rider.gd` |
| `moves.bin was written after the last change to Moves` fails | Make the crowd's movements again (table above) |
| `SHADER ERROR` | The line number belongs to the shader with its includes; look for the name it prints |
| A picture is black or empty | Too little time: `T=500`, one scene only |
| A test fails only sometimes | Run it three times alone. If it fails once, it is a real fault: usually it depends on the time of a frame |
| `overlap` test fails | `.venv/bin/python tools/world/check_world.py` prints what and where. Move the thing, do not add an exception |
| `git apply` or a merge has conflicts | Open the file, look for `<<<<<<<`, keep **both** changes, remove the marker lines |
| `kit.glb` or `moves.bin` conflicts | `git checkout --ours <file>`, finish the merge, then make the file again |
