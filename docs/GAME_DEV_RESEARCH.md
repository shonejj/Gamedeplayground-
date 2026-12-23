# Game development research: engine, assets, AI tooling

Researched 23 December 2026. Versions, prices and licences change, so re-check anything you rely on before release.

**How sure each claim is**

| Tag | Meaning |
|---|---|
| **[T]** | Tested by building it with Godot 4.8 on Linux |
| **[R]** | Read on the official page or package registry |
| **[S]** | Seen in search results from the official site, full page not opened |
| **[3]** | Third-party source only |
| **[?]** | Not verified, treat as a lead |

---

## 1. Decision

**Use Godot 4.8 (standard build, not .NET), with GDScript and the Compatibility renderer.**

- One project exports to Android, Windows, Linux, macOS, iOS and WebAssembly. [T, details in section 2]
- MIT licence. The licence does not cover the games you make, so there are no royalties. You only include Godot's copyright notice. [R]
- Current stable is 4.8, released 10 December 2026. [R]
- Its files are plain text and it runs from the command line, so an AI agent can write, build and test the game without a screen. [T]

Two choices to lock in now, because they are expensive to change later:

1. **GDScript, not C#.** Godot 4 C# projects cannot be exported to the web, and the 4.8 docs still say so. [R] Choosing C# loses the browser version.
2. **Compatibility renderer.** It is the only one that works on the web (WebGL 2.0, no WebGPU yet). [R] Forward+ looks better but would give the browser a different look from everything else.

---

## 2. Export test results

One small project (keyboard, mouse and touch) was exported from a Linux machine with no Mac or Windows PC.

| Target | You get | Result | What is still needed |
|---|---|---|---|
| Linux | single executable, 76 MB | **Built and ran** | nothing |
| Web | HTML + WASM, 32 MB (9.6 MB gzipped) | **Built and ran** in Chromium at desktop and phone size, with mouse and touch | test on a real iPhone in Safari |
| Windows | single `.exe`, 104 MB | **Built**, not run | run on Windows; code signing to avoid SmartScreen warnings |
| macOS | `.app` in a `.zip`, Intel + Apple Silicon, 59 MB | **Built**, not run | Apple account to notarise |
| iOS | Xcode project | **Project generated**, no `.ipa` | a Mac or macOS cloud runner, plus Apple account |
| Android `.apk` | signed APK, 51 MB (64-bit ARM + x86) | **Built**, signature verified, not run | test on a real phone; your own signing key |
| Android `.aab` | Google Play upload file, 26 MB (64-bit ARM only) | **Built and signed**, not uploaded | Google Play account |

Notes:

- **"ISO for Mac":** Mac apps ship as `.app`, `.zip` or `.dmg`, not ISO. Linux can make the `.zip`; a `.dmg` can only be made on macOS. [S]
- **iOS cannot be finished without macOS.** Godot itself says: "`.ipa` can only be built on macOS". [T] This is Apple's rule and applies to most engines. You do not need to own a Mac: GitHub's macOS runners do the job. [S]
- **Web build uses the single-threaded mode**, so it needs no special server headers. [T]
- The APK targets API 36 and passes the 16 KB alignment check, matching Google's current rules. It installs on Android 7.0 and later. [T]
- Godot 4.8 can download the Android and Java SDKs for you from inside the editor. [R]
- Oldest systems supported with this setup: Windows 10, macOS 11 (Intel) or 13 (Apple Silicon), Android 7.0, iOS 15. [R]

### Browser limits to design around [R]

- Online play in the browser works only over **HTTP, WebSocket or WebRTC**. If multiplayer is planned, use one of these from day one.
- Default web audio has **no audio effects or reverb**, and no procedural sound.
- The game **pauses when the player switches tabs**.
- Full screen and mouse capture only work in response to a click or key press.
- Saves need cookies allowed, and do not survive private browsing.
- Safari has more WebGL 2.0 bugs than other browsers, so test there early.

---

## 3. Engines compared

| Engine | Licence / cost | Language | All 6 targets? | Why not first choice |
|---|---|---|---|---|
| **Godot 4.8** | MIT, free | GDScript | Yes | **Recommended** |
| Defold | Free, Apache-derived licence, no royalties [S] | Lua | Yes [S] | Best runner-up for small 2D or web games. Weaker 3D, smaller community. Says iOS builds need no Xcode [S], but older forum posts dispute signing [S] |
| Unity 6 | Free under $200k revenue and funding, then paid [S] | C# | Yes, incl. mobile browsers [S] | Closed source, terms have changed before, heavier for an AI agent to drive |
| Unreal 5.9 | 5% royalty after $1M [S] | C++ / Blueprint | No official web export found [?] | Fails the browser requirement |
| Bevy 0.20 | MIT / Apache [3] | Rust | Yes [S] | Own docs warn of missing features and breaking changes about every 3 months [S] |
| Phaser 4.3 + Capacitor 9 + a desktop wrapper | MIT [R] | TypeScript | Yes, via wrappers | Web first. Good for simple 2D, but you maintain three toolchains |
| Flame 1.38 | [?] | Dart | Yes, via Flutter [?] | 2D only, smaller game ecosystem |

---

## 4. Free assets you can sell a game with

### Tier 1: start here, no credit required

| Source | What | Licence | Watch out for |
|---|---|---|---|
| [Kenney](https://kenney.nl/assets) | 2D, 3D, UI, audio, fonts | CC0 [S] | nothing |
| [KayKit](https://kaylousberg.itch.io/) | Rigged, animated low-poly characters, dungeons | CC0 on packs checked [S] | some extras are paid |
| [Quaternius](https://quaternius.com/) | Low-poly 3D, characters, animations | **CC0 or its own "QAL" licence, per pack** [S] | many guides wrongly say "all CC0". QAL allows commercial use, bans reselling the assets |
| [Poly Haven](https://polyhaven.com/) | HDRIs, textures, models | CC0 [S] | realistic files are large, shrink for mobile and web |
| [ambientCG](https://ambientcg.com/) | PBR materials | CC0 [S] | same |
| [Sonniss GDC bundles](https://gdc.sonniss.com/) | Professional sound effects | Royalty-free, commercial, no credit [S] | **AI training banned** |
| [Google Fonts](https://fonts.google.com/) | Fonts | Mostly OFL, commercial use OK [S] | ship the licence text with the font |

### Tier 2: good, with conditions

| Source | What | Condition |
|---|---|---|
| [Incompetech](https://incompetech.com/) | Music | CC BY 4.0, credit required [S] |
| [Game-icons.net](https://game-icons.net/) | 4,000+ icons | CC BY 3.0, credit required [S] |
| [Freesound](https://freesound.org/) | Sound effects | Per file. **Filter to CC0**; BY-NC cannot be used commercially [S] |
| [OpenGameArt](https://opengameart.org/) | Everything | Per file. **Use CC0 or OGA-BY.** Its own FAQ says GPL, CC-BY-SA and CC-BY can conflict with Apple's App Store terms [S] |
| [Mixamo](https://www.mixamo.com/) | Character animation | Free in commercial games, no credit; never share the raw files; no ML training [S] |
| [Fab](https://www.fab.com/) | Marketplace, some free | Standard License is not limited to Unreal [S]; check each listing |
| itch.io asset packs | 2D packs especially | Set by each author, read every page |

### Avoid

- Anything marked **NC** (non-commercial), **ND** (no derivatives) or with no licence stated.
- Sprites or sounds ripped from existing games, and fan art of existing characters.
- "Free" AI generator output: sources disagree on whether the free tiers of Meshy and Tripo allow commercial use. [3] Use a paid plan or read the current terms first.

### Rule for this project

Log every asset the day it is added. Reconstructing this at launch is painful.

```
| File | Source URL | Author | Licence | Credit text needed | Date |
```

---

## 5. AI agent tooling

### Skills (teach the agent good Godot practice)

| Skill set | Stars | Licence | Notes |
|---|---|---|---|
| **[GodotPrompter](https://github.com/jame581/GodotPrompter)** (pick this) | 1.1k | MIT | 59 skills, 9 agents, checked against 4.8 [R] |
| [Game-Dev-Agentic-Skills](https://github.com/thedivergentai/gd-agentic-skills) | 1.1k | LGPL-3.0 | 99 Godot skills, 27 genre blueprints. Install only what you need; its README warns against `--all` [R] |
| [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | not checked | Apache-2.0 [3] | several engines, with a router |
| [Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) | 44k | MIT | Full studio process: 49 agents, 75 skills. A template to start from, heavy for a small game [R] |
| [godogen](https://github.com/htdt/godogen) | 7.9k | MIT | Engine guide plus AI asset generation; paid API keys for most generators [R] |

```bash
claude plugins marketplace add jame581/skillsmith
claude plugins install godot-prompter@skillsmith
```

Also listed in the Claude plugin directory: **Godot Optimization** (performance), **SpriteCook** (2D art generation), **Mojulo** (3D models, exports to Godot), **Playgama** (web game publishing), and Unity's official plugin.

### MCP servers (let the agent drive the open Godot editor)

Not needed at first. The command line already covers build, run and test. Add one when working on your own computer with the editor open.

| Server | Stars | Latest | Notes |
|---|---|---|---|
| **[godot-ai](https://github.com/hi-godot/godot-ai)** (pick this) | 4.3k | 4.6.2, 15 Dec 2026 | MIT. Godot 4.7+. Sends telemetry, opt out with `GODOT_AI_DISABLE_TELEMETRY=true` [R] |
| [godot-mcp (hybridindie)](https://github.com/hybridindie/godot-mcp) | 103 | 2026.12.11 | MIT. 208 tools, validated on 4.8, states no telemetry [R] |
| [godot-mcp (tugcantopaloglu)](https://github.com/tugcantopaloglu/godot-mcp) | 570 | 3.4.0, 4 Dec 2026 | MIT. Can edit any project folder unless `GODOT_MCP_ALLOWED_DIRS` is set [R] |
| [godot-mcp (Coding-Solo)](https://github.com/Coding-Solo/godot-mcp) | 7.3k | 0.1.1, Feb 2026 | MIT. Most popular, but no npm release for 10 months [R] |
| [blender-mcp](https://github.com/ahujasid/blender-mcp) | not checked | 2.0.0, 16 Sep 2026 | MIT. Drives Blender. If telemetry is on, its terms reportedly allow AI training on your prompts and screenshots [3], so turn it off |

**Security:** these tools run code with your account's permissions. Install one, not five, pin its version, and commit your work before letting it make changes.

---

## 6. Godot add-ons

Add one only when a feature needs it. Native (GDExtension) add-ons must be compiled for the web separately, and turning them on makes the web build need special server headers. [R] Prefer GDScript add-ons.

| Need | Add-on | Licence | Godot | Type |
|---|---|---|---|---|
| Menus, settings, pause, credits | [Maaack's Game Template](https://github.com/Maaack/Godot-Game-Template) | MIT | 4.8 | GDScript |
| Unit tests | [GUT](https://github.com/bitwes/Gut) | MIT | up to 4.7.x listed | GDScript |
| Unit tests | [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) | MIT | 4.8 dev build listed | GDScript / C# |
| Lint and format | [gdtoolkit](https://github.com/Scony/godot-gdscript-toolkit) | MIT | 4.8.0 | Python tool |
| Camera | [Phantom Camera](https://github.com/ramokz/phantom-camera) | MIT | 4.4+ | GDScript |
| Dialogue | [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) | MIT | 4.6+ | GDScript |
| Enemy AI | [LimboAI](https://github.com/limbonaut/limboai) | MIT-style | 4.8 | **Native**, check web/mobile |
| 3D terrain | [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT | 4.x | **Native**, check web/mobile |
| Steam | [GodotSteam](https://codeberg.org/godotsteam/godotsteam) | [?] | 4.x | Desktop only. Moved from GitHub to Codeberg, Dec 2026 |
| Android purchases | [Play Billing](https://github.com/godot-sdk-integrations/godot-google-play-billing) | MIT | 4.2+ | Android only |
| Mobile ads | [AdMob plugin](https://github.com/poingstudios/godot-admob-plugin) | MIT | 4.5+ | Android and iOS |

All rows read from the project pages. [R]

**Build automation:** [setup-godot](https://github.com/chickensoft-games/setup-godot) (MIT, runs on macOS, Windows and Ubuntu) covers every target. [godot-ci](https://github.com/abarichello/godot-ci) (MIT) is a Docker alternative with no iOS support. [R] For TestFlight uploads see [godot-ios-upload](https://github.com/dulvui/godot-ios-upload). [S]

**Free creative tools:** Blender (3D), Krita (painting), Pixelorama or LibreSprite (pixel art), LDtk or Tiled (levels), Material Maker (textures), Audacity (audio editing), LMMS (music), jsfxr (retro effects). Krita's site confirms you own what you make [S]; the other licences were not checked. [?]

---

## 7. Publishing: cost and rules

| Where | Cost | Rules that can delay you |
|---|---|---|
| Web on itch.io | Free | 500 MB total, 200 MB per file, 1,000 files [S, forum posts] |
| Google Play | $25 once [?] | New personal accounts: **12 testers for 14 days in a row** before release [S]. Must target API 36 [R]. 16 KB support enforced on updates from 1 Feb 2027 [R] |
| APK shared directly | Free | Developer verification began 30 Sep 2026 in Brazil, Indonesia, Singapore and Thailand, and goes global from 2027 [R] |
| Apple App Store | **$99 per year** [R] | Must be built with Xcode 26 or later [R] |
| macOS outside the store | same $99 account | Needed to notarise, otherwise macOS warns users |
| Steam | about $100 per game [?] | AI-made content must be declared [3] |
| macOS build runner | Free on public GitHub repos; about $0.062/min on private [S] | |

**Suggested order:** Web → Windows/Linux → Android → macOS/iOS. Web is free and instant to share, and the Apple fee can wait until the game is worth it.

---

## 8. Design rules that keep one codebase working everywhere

1. **Design for the weakest target**, a mid-range phone browser. Everything else is then easy.
2. **Use named input actions** (`jump`, `move_left`), never raw keys. Map keyboard, gamepad and touch to the same action.
3. **Let the screen stretch:** `canvas_items` mode with `expand` aspect, and keep UI anchored to the edges.
4. **Keep the web download small.** The engine alone is about 10 MB compressed; aim for under 50 MB in total.
5. **Save only to `user://`**, which works on every platform.
6. **Start sound after the first tap or click.** Browsers block it before that.
7. **Export every target on every merge**, so a break is found the same day.

---

## 9. Build commands

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Web"     build/web/index.html
godot --headless --path . --export-release "Windows" build/windows/game.exe
godot --headless --path . --export-release "Linux"   build/linux/game.x86_64
godot --headless --path . --export-release "macOS"   build/macos/game.zip
godot --headless --path . --export-release "iOS"     build/ios/game.zip    # Xcode project off macOS
godot --headless --path . --export-release "Android" build/android/game.apk
# First Google Play .aab build only: add --install-android-build-template,
# and turn on "Use Gradle Build" + AAB format in the Android preset
```

The output folder must exist first, and the names in quotes must match `export_presets.cfg`.

---

## 10. Main sources

- Godot: [releases](https://github.com/godotengine/godot/releases) · [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) · [iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html) · [macOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html) · [Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)
- Engines: [Defold](https://defold.com/) · [Unity pricing](https://unity.com/products/pricing-updates) · [Unity web support](https://docs.unity3d.com/Manual/webgl-browsercompatibility.html) · [Unreal licence](https://www.unrealengine.com/license) · [Bevy](https://bevy.org/learn/quick-start/introduction/)
- Licences: [Kenney](https://kenney.nl/support) · [Quaternius](https://quaternius.com/faq.html) · [Poly Haven](https://polyhaven.com/license) · [ambientCG](https://docs.ambientcg.com/license/) · [KayKit](https://kaylousberg.itch.io/kaykit-adventurers) · [Sonniss](https://sonniss.com/gdc-bundle-license/) · [OpenGameArt](https://opengameart.org/content/faq) · [Freesound](https://freesound.org/help/faq/) · [Mixamo](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) · [Fab](https://www.fab.com/eula) · [Google Fonts](https://developers.google.com/fonts/faq) · [Incompetech](https://incompetech.com/music/royalty-free/faq.html) · [Game-icons](https://game-icons.net/about.html)
- Stores: [Play target API](https://developer.android.com/google/play/requirements/target-sdk) · [16 KB pages](https://developer.android.com/guide/practices/page-sizes) · [Android developer verification](https://developer.android.com/developer-verification) · [Play testing rule](https://support.google.com/googleplay/android-developer/answer/14151465) · [Apple programme](https://developer.apple.com/programs/whats-included/) · [Apple SDK rule](https://developer.apple.com/news/upcoming-requirements/) · [GitHub runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing)
