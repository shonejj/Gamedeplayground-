# Making the mountain, models, sound and music

Everything you see and hear in Powderwing, except the font, is made by scripts in `tools/`. So it is original, free of licence worries, and can be rebuilt or changed at any time:

```bash
tools/build_assets.sh
```

A full rebuild takes about three minutes and gives the same result every time. What each technique is for: [realistic look, movement and sound](realism.md).

## The mountain

```bash
.venv/bin/python tools/world/make_world.py
```

| Step | File | What it holds |
|---|---|---|
| Shape | `tools/world/peaks.py`, `rivers.py`, `land.py` | Peaks and ridges as lines with heights; water that cuts gullies into them; then gorge, lake, building places and ski runs |
| Landmarks | `tools/world/landmarks.py`, `kit_landmarks.py` | Where the ice arch, the ring of rock and the frozen waterfall stand, and their models |
| Contents | `tools/world/make_world.py` | Flags, lifts, bridges, houses, slalom gates, rings, forests, rocks |
| Building sites | `tools/world/placing.py` | Even ground for stations and houses, and arches beside the runs |
| Lift lines | `tools/world/ropeway.py` | Pylons, cables, and the room that cars need |
| Result | `game/mountain/world/` | Heights, ground kinds, tree list, places, map picture |

Then look for things that stand inside each other, hang in the air or block a way:

```bash
.venv/bin/python tools/world/check_world.py
```

It prints a line for each problem, with the place and how deep it is. Run `tools/check.sh` afterwards. The play tests walk, ski, climb and ride through the new mountain and tell you what no longer works.

## Models

| Script | Makes |
|---|---|
| `make_people.py` | One skier with 23 bones and clothes, and a light version for everyone else |
| `make_kit.py` | Houses, bridges, gates, lamps, benches, snowman, wing, skis, skates, goals, ice lanterns |
| `kit_lifts.py` | Stations, cable cars, chairs and pylons. Part of `make_kit.py`, which you run |
| `make_trees.py` | Firs: branches with modelled needles, whole trees, and pictures of them for far away |
| `make_cliffs.py` | Broken rock: five cliffs, three great buttresses and four boulders |

`make_people.py` reads the human body from MakeHuman. Get it once with `git clone https://github.com/makehumancommunity/mpfb2 ~/makehumancommunity/mpfb2`. Without it, the rebuild leaves the people as they are.

To use a building made elsewhere, for example in [Blender](https://www.blender.org) or from [Kenney](https://kenney.nl) or [Quaternius](https://quaternius.com), give it the same name in the kit file. The kit stores three things in each corner of a model: its material and tint (vertex colour), how open it is to the light, and how open it is to falling snow (second texture coordinates). `parts.py` works them out.

## Surfaces

| Script | Paints |
|---|---|
| `make_surfaces.py` | Snow, ski tracks, rock, cracked ice, clouds, snowflakes, powder |
| `make_materials.py` | 16 materials for buildings and gear: planks, logs, steel, stone, glass, cloth and so on |

All of them repeat without a seam. Rock, wood, stone, concrete, steel, paint and shingles start from scans of real surfaces. `scans.py` fetches them from Poly Haven the first time, about 30 MB, and checks that they are the same files as before. To use another one, look it up on [polyhaven.com](https://polyhaven.com/textures), and put its name and the four MD5 sums from `https://api.polyhaven.com/files/<name>` into the list there.

## Sound

`tools/world/make_sounds.py` makes all 64 sounds: skis, skates, steps, wind, wing, motor, village, birds, bells. To check the result, record scripted moments of the real game:

```bash
tools/listen.sh build/listen     # one minute; writes sound.wav, a picture and a table of loudness
```

`life/soundscape.gd` decides what you hear and how loudly. The retro sounds of the earlier prototype are in `tools/sfx/make_sfx.mjs`.

## Music

`tools/music/make_music.py` holds chords and a melody as numbers and plays them with real instrument samples (FluidSynth). It makes a seamless loop. For finished music, use it as a sketch for a composer, or see the [AI music options](tools.md#ai-music-voice-and-sound).

## Pictures and film

```bash
tools/film.sh powderwing.mp4            # plays scripted scenes and films them
```

```bash
tools/look.sh build/look lake gorge          # still views from fixed places
tools/look.sh --play build/look ski glide    # pictures of short played scenes
```

`RENDERER=mobile` or `RENDERER=gl_compatibility` in front shows what phones and browsers draw.

## The opening picture

`tools/world/make_opening.py` builds a small landscape with our own noise and erosion, draws it with Blender (`pip install bpy`) by night and at dawn, and writes the line of the skier beside it. `quick` makes a small one to look at. `tools/world/make_icons.py` draws the signs of the menu and the touch buttons.

## Pixel sprites from 3D models (earlier prototype)


![Hero sprite sheet](images/hero_sheet.png)

Drawing 8 directions of every animation by hand would take months. Instead, one 3D model is photographed from 8 sides, and each photo is turned into clean pixel art: three flat light steps, the game's 24 colours only, and a 1-pixel outline.

```bash
.venv/bin/python tools/sprites/render_sprites.py art/models/hero.glb game/assets/sprites/hero \
  --anim idle:4 --anim walk:8 --anim jump:2:once --anim attack:4:once
```

`--anim walk:8` means "take the animation called walk, use 8 frames". Add `:once` if it should not loop.

**Use any model.** `.glb`, `.gltf`, `.fbx` and `.blend` all work, from any source:

| Source | Good for |
|---|---|
| Our own scripts in `tools/sprites/models/` | Simple characters and props. Copy `slime.py` to start |
| [KayKit](https://kaylousberg.itch.io) and [Quaternius](https://quaternius.com) | Free animated characters and animals |
| [Blender](https://www.blender.org) | Anything you model yourself |
| AI 3D generators | Quick drafts. Check each tool's terms first |

| Option | Meaning |
|---|---|
| `--size 96` | Frame size in pixels. Use 96 or more for big enemies |
| `--scale 2` | Make the model bigger |
| `--outline none` | No outline |
| `--fps 12` | Playback speed |

Then in Godot: add a `Sprite3D`, attach `characters/directional_sprite.gd`, and type the sheet name.

### Colours

All art shares 24 colours, listed in `tools/palette.py`. This is what makes art from different sources look like one game. Change a colour there, rebuild, and the whole game follows.

### Tiles and effects

`tools/textures/make_tiles.py` makes the ground, walls, dust, sword swing, buttons and icon. A tile is 32×32 pixels and covers 1 metre. You can also paint a tile in [Pixelorama](tools.md#drawing-and-modelling), save it with the same name, and remove it from the script.
