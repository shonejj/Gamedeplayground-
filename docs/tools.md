# Tools and AI

Checked in December 2026. **Tested** means it was run for this project. **Read** means its own page was read. **Listed** means search results only, so check the terms before you rely on it.

## Already set up

`tools/setup.sh` or the Docker toolbox installs these.

| Tool | Used for | Licence | Status |
|---|---|---|---|
| Godot 4.8 | Game engine | MIT | Tested |
| Blender 5.3 (as a Python module) | People, trees, rocks, buildings; sprites of the earlier prototype | GPL; what you make is yours | Tested |
| NumPy, SciPy, Pillow | The mountain, surfaces and sounds | BSD, BSD, MIT-CMU | Tested |
| MakeHuman (MPFB 2) | Human bodies with joints | Code GPL-3.0, bodies CC0 | Tested |
| jsfxr 1.4 | Retro sound effects | Unlicense | Tested |
| FluidSynth with FluidR3 | Music from notes | LGPL, MIT | Tested |
| ffmpeg, sox | Audio and video conversion | LGPL/GPL | Tested |
| ImageMagick, pngquant, gifsicle | Image batch work, GIFs for posts | Free licences | Installed |
| gdtoolkit 4.8 | Code style checks | MIT | Tested |
| git-cliff 2.14 | Changelog | MIT / Apache 2.0 | Tested |
| Zensical 0.1 | This website | MIT | Tested |
| Playwright | Browser tests | Apache 2.0 | Tested |

FluidSynth, ffmpeg, sox and the image tools come with the Docker toolbox. Without Docker: `sudo apt install fluidsynth fluid-soundfont-gm ffmpeg sox`.

## Install yourself when needed

### Drawing and modelling

| Tool | Best for | Price and licence |
|---|---|---|
| [Pixelorama](https://orama-interactive.itch.io/pixelorama) | Pixel art and animation, also in the browser | Free, MIT |
| [LibreSprite](https://libresprite.github.io) | Pixel art, classic layout | Free, GPL-2.0 |
| [Aseprite](https://www.aseprite.org) | The industry favourite | Paid once |
| [Blockbench](https://www.blockbench.net) | Simple blocky 3D models, ideal for our sprite maker | Free, GPL-3.0 |
| [Blender](https://www.blender.org) | All other 3D work | Free, GPL |
| [Krita](https://krita.org) | Painting, key art, store pictures | Free, GPL-3.0 |
| [Material Maker](https://www.materialmaker.org) | Seamless textures | Free, MIT |

You own what you draw with these, whatever the program's own licence is.

### Sound

| Tool | Best for | Price and licence |
|---|---|---|
| [Audacity](https://www.audacityteam.org) | Recording and cutting sound | Free, GPL |
| [LMMS](https://lmms.io) | Writing music | Free, GPL-2.0 |

## AI for pictures

### Online services (no strong computer needed)

| Service | Strength | Terms | Cost |
|---|---|---|---|
| [PixelLab](https://www.pixellab.ai) | Made for game sprites: 4 or 8 directions, animation, tiles. Connects to Claude Code | You own the results and may sell them. You may not train AI on them. **Read** | Small free tier, then from about $12 a month (**Listed**) |
| [Retro Diffusion](https://www.retrodiffusion.ai) | Pixel art without a subscription | **Listed** | Pay per use |
| SpriteCook | Sprites from inside Claude (plugin) | **Listed** | Not checked |

For realistic pictures and 3D models, see [what to use to generate pictures like the references](realism.md#what-to-use-to-generate-pictures-like-the-references).

**Suggestion:** Powderwing needs no pixel art, so there is nothing to buy now. For a pixel-art game, try PixelLab's free tier for portraits and item icons, and use our own 3D-to-sprite maker for characters, because AI still struggles to keep one character identical over 8 directions and many frames.

To connect PixelLab, make a key on their site and run this on your computer. Never put the key in the repo.

```bash
claude mcp add pixellab https://api.pixellab.ai/mcp -t http -H "Authorization: Bearer YOUR_KEY"
```

### On your own computer (free, private)

Needs an **NVIDIA graphics card**, 12 GB of memory or more to be comfortable, and the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html).

```bash
docker compose -f tools/docker/compose.yaml --profile ai up comfyui
```

Then open <http://localhost:8188>.

!!! warning "Not tested yet"
    The cloud machine used to set this up has no graphics card. The Docker file is valid and the image exists, but nobody has generated a picture with it yet. ComfyUI has no official Docker image, so this uses a popular community one (YanWenKun).

| Model | Why | Licence |
|---|---|---|
| FLUX.2 klein **4B** | Good quality, about 8.4 GB of graphics memory | Apache 2.0, free to sell results |
| `Limbicnation/pixel-art-lora` | Makes that model draw pixel art | Apache 2.0 |
| Qwen-Image-2512 | Better at text and detail, needs more memory | Apache 2.0 |

Avoid models with "research" or "non-commercial" licences, such as the bigger FLUX klein sizes and newer Qwen releases, unless you have read the terms.

After generating, run pictures through the game palette so they match.

## AI music, voice and sound

| Tool | Makes | Licence | Needs |
|---|---|---|---|
| ACE-Step 1.5 | Full songs | Code MIT. The download page for the model did not state its own licence, so confirm first | Graphics card |
| Stable Audio 3 (small) | Sound effects | Free to sell below $1M yearly income | Graphics card helps |
| Kokoro | Voices | Apache 2.0 | Normal computer |
| Piper | Voices | GPL-3.0 | Normal computer |

Do not use MMAudio or Sony Woosh in this game: their models are for non-commercial use only.

## Two rules when using AI art

1. **Write it down.** Add a line to [credits](credits.md): tool, date, what it was used for. Steam asks you to declare AI content that players see.
2. **Change it by hand.** In the US and some other countries, purely AI-made pictures get no copyright. Your own edits help protect your work.
