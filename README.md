# Gamedeplayground

A 2.75D pixel-art action RPG made with Godot 4.8: platforming, exploring for new abilities, survival, light souls-like fights and tower defence. The world is real 3D drawn as crisp pixels, so the camera changes angle from area to area.

**[Play in the browser](https://shonejj.github.io/Gamedeplayground-/play/)** · **[Download](https://github.com/shonejj/Gamedeplayground-/releases/latest)** · **[Documentation](https://shonejj.github.io/Gamedeplayground-/)** · **[Changelog](CHANGELOG.md)**

| | |
|---|---|
| ![Exploring the camp](docs/images/camp.png) | ![Defending the beacon](docs/images/field.png) |
| ![Climbing the ramparts](docs/images/ramparts.png) | ![Facing the Slime King](docs/images/throne.png) |

One project builds for Windows, Linux, macOS, web, Android and iOS.

## Start working on it

```bash
tools/setup.sh                          # Godot and the asset tools, inside this folder
.tools/godot --path game --editor       # open the project
tools/check.sh                          # style checks and play tests
tools/build_assets.sh                   # rebuild sprites, textures, sounds, music
```

On Windows or macOS, install Godot 4.8 (standard version) and open `game/project.godot`. More in [Set up your computer](docs/getting-started.md).

| Read | For |
|---|---|
| [The game](docs/design/overview.md), [systems](docs/design/systems.md), [roadmap](docs/design/roadmap.md) | The plan |
| [Asset pipeline](docs/asset-pipeline.md), [tools and AI](docs/tools.md), [free library](docs/free-library.md) | Making and finding art and sound |
| [How to release](docs/releasing.md) | Versions, builds, website |
| [Credits](docs/credits.md), [research report](docs/GAME_DEV_RESEARCH.md) | Licences and sources |

## Licence

[MIT](LICENSE). Third-party parts are listed in [credits](docs/credits.md).
