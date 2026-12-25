# Credits and licences

Every asset and library in the game. **Add a line here whenever you add something.** It takes a minute now and saves days before launch.

## In the game

| What | Made by | Licence | Notes |
|---|---|---|---|
| Bodies and joints of the people | [MakeHuman](https://github.com/makehumancommunity/mpfb2) community | CC0 1.0 | Read by `tools/world/make_people.py`. Clothes are original |
| Rock, timber, stone walls, concrete, steel, paint and roof shingles | [Poly Haven](https://polyhaven.com): Amal Kumar ([1](https://polyhaven.com/a/marble_cliff_06), [2](https://polyhaven.com/a/marble_cliff_05)), Rob Tuytel ([1](https://polyhaven.com/a/rough_wood), [2](https://polyhaven.com/a/metal_plate_02), [3](https://polyhaven.com/a/green_metal_rust), [4](https://polyhaven.com/a/roof_slates_02)), Rico Cilliers, Charlotte Baglioni and Dario Barresi ([1](https://polyhaven.com/a/japanese_stone_wall), [2](https://polyhaven.com/a/concrete_wall_006)) | CC0 1.0 | Scans of real surfaces, downloaded 2026-12-24, recoloured by `tools/world`. Read by `scans.py` |
| Cliffs and boulders | [Poly Haven](https://polyhaven.com): Dario Barresi ([1](https://polyhaven.com/a/rock_face_01)), Dario Barresi and Rico Cilliers ([1](https://polyhaven.com/a/rock_face_02), [2](https://polyhaven.com/a/mountainside), [3](https://polyhaven.com/a/namaqualand_cliff_02)), Jenelle van Heerden and Rico Cilliers ([1](https://polyhaven.com/a/namaqualand_cliff_01)), Greg Zaal and Rico Cilliers ([1](https://polyhaven.com/a/namaqualand_boulder_02)), Jenelle van Heerden and Dario Barresi ([1](https://polyhaven.com/a/namaqualand_boulder_03), [2](https://polyhaven.com/a/namaqualand_boulder_05)), Jenelle van Heerden ([1](https://polyhaven.com/a/namaqualand_boulder_04)) | CC0 1.0 | Scans of real rock, downloaded 2026-12-24, made small by `tools/world/make_cliffs.py` |
| The mountain, all other models and surfaces, touch buttons | This project, with `tools/world` | Same as the project | Original |
| All sounds of the mountain | This project, with `tools/world/make_sounds.py` | Same as the project | Original |
| Sound effects of the earlier prototype | This project, with jsfxr | Same as the project | Original |
| Snow theme, and the earlier camp theme | This project, played with the FluidR3 GM soundfont | Music: the project's. Soundfont: MIT | Composed in `tools/music` |
| Fredoka (font) | The Fredoka Project Authors | SIL Open Font License 1.1 | From Google Fonts. A few letters of it are also inside the loading page. Licence text in `game/mountain/ui` |
| Sprites, tiles and icon of the earlier prototype | This project, with `tools/sprites` and `tools/textures` | Same as the project | Original |
| Pixelify Sans (font, earlier prototype) | The Pixelify Sans Project Authors | SIL Open Font License 1.1 | Licence text in `game/assets/fonts` |
| Godot Engine | Juan Linietsky, Ariel Manzur and contributors | MIT | Show the licence in the game's credits screen before 1.0. The browser version uses a smaller, changed build, see `tools/engine` |

AI-made pictures, sound or music in the game: **none so far**. The code, 3D model recipes, sound recipes and the melodies were written with Claude.

## Template for new lines

```text
| What | Made by | Licence | Link, date downloaded |
```

## Main references

- [Godot 4.8 documentation](https://docs.godotengine.org/en/4.8/): exporting, Compatibility renderer, web limits
- [GodotPrompter](https://github.com/jame581/GodotPrompter) (MIT): Godot guides used by Claude
- [Semantic Versioning](https://semver.org) and [Conventional Commits](https://www.conventionalcommits.org)
- [Research report](GAME_DEV_RESEARCH.md): engine comparison, licences, store rules, with sources
