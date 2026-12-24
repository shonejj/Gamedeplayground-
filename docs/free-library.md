# Free add-ons and assets

This list was collected for the [earlier role-playing prototype](prototype/overview.md), and its stage numbers mean that plan. Powderwing uses none of it so far. Useful next: **Dialogue Manager** when people on the mountain start to talk, and the CC0 model packs below.

**Read** means the project's own page was read in December 2026. **Listed** means it was found in search or a catalogue only: open the page and check the licence before using it.

## Add-ons for Godot

The game uses none of these yet. Every add-on is something to update and debug, so add one only when its system starts to grow.

| Add-on | For | Godot | Licence | Verdict |
|---|---|---|---|---|
| [Dialogue Manager 4](https://github.com/nathanhoad/godot_dialogue_manager) | Branching talks | 4.6+ | MIT | **Add in stage 2.** Listed |
| [GLoot](https://github.com/peter-kish/gloot) | Inventory with grids, weight, slots | 4.4+ | MIT | Add in stage 3 if simple counts are not enough. Read |
| [QuestSystem](https://github.com/shomykohai/quest-system) | Quests as files | 4.4+ | MIT | Good fit for a small number of quests. Read |
| [Questify](https://github.com/TheWalruzz/godot-questify) | Quests drawn as a graph | 4.x | MIT | If quests start to branch a lot. Read |
| [Beehave](https://github.com/bitbrain/beehave) | Enemy brains | 4.5+ | MIT | For bosses, from stage 2. Works on the web. Read |
| [MetSys](https://github.com/KoBeWi/Metroidvania-System) | Map, rooms, minimap | 4.6+ | MIT | Built for 2D rooms. Great to learn from, not a direct fit. Read |
| [Dialogic 2](https://github.com/dialogic-godot/dialogic) | Dialogue with portraits | 4.5+ | MIT | Bigger than we need, and may still change between versions. Read |
| [Pandora](https://github.com/bitbrain/pandora) | Database of items and enemies | 4.x | MIT | **Avoid for now:** its page says it is not ready for production. Read |
| [LimboAI](https://github.com/limbonaut/limboai) | Enemy brains, faster | 4.8 | MIT | Native code, which complicates the web build. Prefer Beehave. Listed |

Not usable here: **godot-ink**, because it needs C#, and Godot cannot export C# games to the web.

## Projects to learn from

Read them for ideas and numbers. Copy code only if the licence allows it.

| Project | Shows | Licence |
|---|---|---|
| [Cat's Souls-like Template](https://github.com/catprisbrey/Cats-Godot4-Modular-Souls-like-Template) | Targeting, block, parry, roll, enemy paths, **110+ free 3D animations** | Code Unlicense, art CC0. Read |
| [Tower Defense tutorial (Quiver)](https://github.com/quiver-dev/tower-defense-tutorial) | Towers, waves, economy | Code MIT. Art has a separate licence. Read |
| [Tower Defense Core Lite](https://godotengine.org/asset-library/asset/5557) | Towers and waves as data files | MIT. Listed |
| [Survival Core Lite](https://godotengine.org/asset-library/asset/5555) | Needs, day and night, crafting | MIT. Listed |
| [Third Person Combat Prototype](https://github.com/Snaiel/Godot4ThirdPersonCombatPrototype) | Lock-on camera | Not checked |

The animations in Cat's template are a real find: they are free for any use, and our sprite maker can turn them into pixel art.

## Art, sound and fonts

| Source | What | Licence |
|---|---|---|
| [Kenney](https://kenney.nl/assets) | Thousands of 2D, 3D, UI and sound assets | CC0 |
| [KayKit](https://kaylousberg.itch.io) | Animated low-poly fantasy heroes, skeletons, dungeons | CC0 for the free packs. Check each page |
| [Quaternius](https://quaternius.com) | Animated 3D characters, monsters, nature | CC0. Check each page |
| [ansimuz Legacy Collection](https://ansimuz.itch.io/gothicvania-patreon-collection) | Gothic side-view characters and backgrounds | Free commercial use per the page. Listed |
| [Anokolisa Forest](https://anokolisa.itch.io/sidescroller-pixelart-sprites-asset-pack-forest-16x16) | Side-view fantasy tiles and hero | Free commercial use per the page. Listed |
| [OpenGameArt](https://opengameart.org) | Everything, mixed quality | Different per file |
| [Freesound](https://freesound.org) | Recorded sounds | Different per file: filter for CC0 |
| [Google Fonts](https://fonts.google.com) | Fonts, some pixel style | OFL: fine to sell inside a game |

**3D packs fit this game better than ready-made 2D sprites.** Our camera moves, so characters need 8 directions. Most 2D packs have one or four. A 3D model gives us all of them.

More sources, with the exact licence wording, are in the [research report](GAME_DEV_RESEARCH.md).

## Licences in one minute

| Licence | Can I sell the game? | What must I do? |
|---|---|---|
| CC0, Unlicense, public domain | Yes | Nothing |
| MIT, Apache 2.0, OFL | Yes | Include the licence text |
| CC BY | Yes | Credit the author |
| CC BY-SA | Yes, with care | Credit, and share changed art under the same licence |
| GPL (code) | Avoid inside the game | It can force you to publish your own code |
| CC BY-NC, "personal use" | **No** | Do not use |
