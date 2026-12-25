# Set up your computer

## Quick way (Linux, or Windows with WSL)

You need `git`, `curl`, `unzip`, [uv](https://docs.astral.sh/uv/) and [Node.js 22+](https://nodejs.org).

```bash
git clone https://github.com/shonejj/Gamedeplayground-.git
cd Gamedeplayground-
tools/setup.sh
.tools/godot --path game --editor
```

`tools/setup.sh` downloads Godot 4.8, checks the download against its official checksum, and installs the asset tools into `.venv/`. It changes nothing outside the project folder.

Add `--templates` if you want to export builds on your own machine. That is a 1.3 GB download, and these files go into Godot's own folder in your home directory.

## Windows and macOS

1. Download **Godot 4.8, standard version** (not .NET) from [godotengine.org](https://godotengine.org/download).
2. Open Godot, choose **Import**, and pick `game/project.godot`.
3. Press **F5** to play.

The game itself needs nothing else. To rebuild art or sound, use Docker (below).

## Docker toolbox

Everything for making assets, in one container. It works the same on Windows, macOS and Linux.

```bash
docker compose -f tools/docker/compose.yaml run --rm toolbox tools/build_assets.sh
```

## Everyday commands

| Command | What it does |
|---|---|
| `tools/check.sh` | Code style, clean import and about 800 play-test checks, in under a minute. Run it before each commit |
| `tools/check.sh lift wing` | Only the mountain tests with "lift" or "wing" in the name |
| `tools/build_assets.sh` | Rebuild the mountain, models, sounds and music |
| `tools/export.sh web` | Build one platform (or several: `web linux android`) |
| `node tools/web_test.cjs build/web` | Test the web build in a real browser: as a computer, as a phone held both ways, with a bad net, and for a long time (needs `npm i playwright`) |
| `node tools/web_measure.cjs build/web phone` | Count what the web build downloads and how much memory it takes |
| `tools/engine/build_web_engine.sh` | Build the small engine of the browser version again (rarely needed) |
| `tools/look.sh --play build/look ski glide` | Take pictures of short played scenes |
| `tools/listen.sh build/listen` | Record and measure the sound |
| `tools/film.sh film.mp4` | Film scripted scenes of the game (Linux, needs `xvfb` and `ffmpeg`) |
| `.tools/godot --path game -- --touch` | Play with the touch controls showing |

## Working with Claude

The repo turns on the [GodotPrompter](https://github.com/jame581/GodotPrompter) plugin through `.claude/settings.json`. It gives Claude up-to-date Godot 4.8 guides (59 skills). In a new Claude Code session, accept the prompt to install it.
