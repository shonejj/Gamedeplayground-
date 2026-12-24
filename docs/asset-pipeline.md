# Making the mountain, models, sound and music

Everything you see and hear in Powderwing, except the font, is made by scripts in `tools/`. So it is original, free of licence worries, and can be rebuilt or changed at any time:

```bash
tools/build_assets.sh
```

A full rebuild takes under two minutes and gives the same result every time.

## The mountain

```bash
.venv/bin/python tools/world/make_world.py
```

| Step | File | What it holds |
|---|---|---|
| Shape | `tools/world/land.py` | Peaks, ridges, gorge, lake and ski runs, as numbers and curves |
| Contents | `tools/world/make_world.py` | Flags, lifts, bridges, houses, slalom gates, rings, forests, rocks |
| Result | `game/mountain/world/` | Heights, ground kinds, tree list, places, map picture |

Run `tools/check.sh` afterwards. The play tests walk, ski, climb and ride through the new mountain and tell you what no longer works.

## Models

`tools/world/make_kit.py` builds every model from simple shapes: people, trees, rocks, cable cars, chairs, pylons, stations, cabins, bridges, the wing. They end up in one file, `kit.glb`.

To use a model made elsewhere, for example in [Blender](https://www.blender.org) or from [Kenney](https://kenney.nl) or [Quaternius](https://quaternius.com), give it the same name in the kit file. Paint parts that should change colour, such as jackets, with see-through vertex colour.

## Surfaces

`tools/world/make_surfaces.py` paints rock, snow, clouds and snowflakes that repeat without a seam.

## Sound effects

Short sounds are one line of numbers each in `tools/sfx/make_sfx.mjs`. Design a sound by ear at [sfxr.me](https://sfxr.me), copy the numbers in, and run `npm run build` in `tools/sfx`. Softer sounds, the wind and the skis are made in `tools/world/make_sounds.py`. In code: `Sfx.play("puff")`.

## Music

`tools/music/make_music.py` holds chords and a melody as numbers and plays them with real instrument samples (FluidSynth). It makes a seamless loop. For finished music, use it as a sketch for a composer, or see the [AI music options](tools.md#ai-music-voice-and-sound).

## Pictures and film

```bash
tools/film.sh powderwing.mp4            # plays scripted scenes and films them
```

Pictures for this website come from `game/tests/tour.tscn`, which plays short scenes of the real game.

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
