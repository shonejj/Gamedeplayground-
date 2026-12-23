# Sprites, tiles, sound and music

Everything in `game/assets/` is made by scripts in `tools/`, so it is original, free of licence worries, and can be rebuilt or changed at any time:

```bash
tools/build_assets.sh
```

A full rebuild takes about 15 seconds and gives exactly the same files every time.

## Characters: from 3D model to pixel sprites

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

## Colours

All art shares 24 colours, listed in `tools/palette.py`. This is what makes art from different sources look like one game. Change a colour there, rebuild, and the whole game follows.

## Tiles and effects

`tools/textures/make_tiles.py` makes the ground, walls, dust, sword swing, buttons and icon. A tile is 32×32 pixels and covers 1 metre. You can also paint a tile in [Pixelorama](tools.md#drawing-and-modelling), save it with the same name, and remove it from the script.

## Sound effects

Each sound in `tools/sfx/make_sfx.mjs` is one line of numbers. Design a sound by ear at [sfxr.me](https://sfxr.me), copy the numbers in, and run `npm run build` in `tools/sfx`. In code: `Sfx.play("jump")`.

## Music

`tools/music/make_music.py` holds chords and a melody as numbers and plays them with real instrument samples (FluidSynth). It makes a seamless loop. For finished music, use it as a sketch for a composer, or see the [AI music options](tools.md#ai-music-voice-and-sound).
