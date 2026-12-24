# Powderwing

A cozy open-world game on one huge snowy mountain, seen from above like a tiny model. Ride the cable cars or climb, then come down on skis, or open your paraglider and fly. Made with Godot 4.8.

**[Play in the browser](https://shonejj.github.io/Gamedeplayground-/play/)** · **[Download](https://github.com/shonejj/Gamedeplayground-/releases/latest)** · **[Documentation](https://shonejj.github.io/Gamedeplayground-/)** · **[Changelog](CHANGELOG.md)**

| | |
|---|---|
| ![Skiing past other skiers](docs/images/ski.jpg) | ![Paraglider above the trees](docs/images/glide.jpg) |
| ![The gondola station](docs/images/station.jpg) | ![Cable cars over the slope](docs/images/gondola.jpg) |
| ![Hollow Village, with lights and people out for a walk](docs/images/village.jpg) | ![Skaters on Mirror Lake](docs/images/lake.jpg) |

One project builds for Windows, Linux, macOS, web, Android and iOS.

## Start working on it

```bash
tools/setup.sh                          # Godot and the asset tools, inside this folder
.tools/godot --path game --editor       # open the project
tools/check.sh                          # style checks and about 800 play-test checks
tools/build_assets.sh                   # rebuild the mountain, models, sounds, music
```

On Windows or macOS, install Godot 4.8 (standard version) and open `game/project.godot`. More in [Set up your computer](docs/getting-started.md).

| Read | For |
|---|---|
| [The game](docs/design/overview.md), [how it plays](docs/design/systems.md), [roadmap](docs/design/roadmap.md) | The plan |
| [Project layout](docs/project-layout.md), [asset pipeline](docs/asset-pipeline.md) | Where things are and how they are made |
| [Realistic look, movement and sound](docs/realism.md) | How it is done, with sources, and what to use to make pictures and models |
| [Tools and AI](docs/tools.md), [free library](docs/free-library.md) | Making and finding art and sound |
| [How to release](docs/releasing.md) | Versions, builds, website |
| [Credits](docs/credits.md), [research report](docs/GAME_DEV_RESEARCH.md) | Licences and sources |

Version 0.1.0 was an [earlier role-playing prototype](docs/prototype/overview.md). Its code is still in the project.

## Licence

[MIT](LICENSE). Third-party parts are listed in [credits](docs/credits.md).
