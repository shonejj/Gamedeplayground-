# How to release

## One-time setup

1. **Turn on the website.** In the GitHub repo: **Settings > Pages > Source: GitHub Actions**.
2. **Make an Android key** (recommended before you share any APK). Without it, every build uses a new temporary key, and players must uninstall the old version before installing a new one.

```bash
keytool -genkeypair -keystore release.keystore -alias game -keyalg RSA -keysize 3072 -validity 10000
base64 -w0 release.keystore
```

In **Settings > Secrets and variables > Actions**, add:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The long text from the second command |
| `ANDROID_KEYSTORE_USER` | `game` |
| `ANDROID_KEYSTORE_PASSWORD` | The password you chose |

!!! danger "Back up the key file"
    Keep `release.keystore` and its password in two safe places, and never in the repo. If you lose it, you cannot update the game for people who installed the APK.

## Make a release

1. On GitHub: **Actions > Release > Run workflow**.
2. Type the version, for example `0.2.0`, and run it.

This updates the version and the changelog, adds the tag, builds all six platforms, publishes the release with checksums and docs, and updates the website.

The unsigned iPhone app is added later, when GitHub has a Mac free. If something fails after the tag was made, run it again with the same version.

Prefer the command line?

```bash
tools/release.sh 0.2.0
git push --atomic origin main v0.2.0
```

## Which number goes up?

| Change | Example |
|---|---|
| Fixes only | 0.2.0 → 0.2.1 |
| New content or features | 0.2.1 → 0.3.0 |
| A test version before a release | 0.3.0-beta.1 (marked as pre-release) |
| The finished game | 1.0.0 |

## The changelog writes itself

It is built from commit messages, so start each one with a type:

| Start with | Section |
|---|---|
| `feat:` | New |
| `fix:` | Fixed |
| `perf:` | Faster |
| `docs:` | Documentation |
| `build:` `ci:` `test:` `refactor:` `chore:` | Behind the scenes |

Example: `feat: add the ember throw ability`.

## What runs by itself

| When | What |
|---|---|
| Every push | Code style, play tests, web build tested in a real browser, docs build |
| Every change on `main` | Website and the playable web version |
| Every release | All builds, checksums, notes, docs copy, website |

Browser screenshots from every check are kept for 14 days under **Actions > Checks > Artifacts**.

## The engine of the browser version

`tools/engine/web.zip` is Godot 4.8 made smaller, with a few changes so that it loads faster and needs less memory. It is kept in the repository, so nothing has to be done for a normal release. After moving to another Godot version, or when something new works everywhere except in the browser:

1. Look at `tools/engine/web.py`. It lists which parts of the engine are in.
2. Run `tools/engine/build_web_engine.sh`. It downloads Godot's source, applies `web.patch`, and builds `web.zip` again.

## iPhone and iPad

Apple only allows building on a Mac. GitHub's free Mac machine compiles an unsigned app to prove that it builds. To install it on a phone or publish it you need:

1. A Mac with Xcode, or a paid cloud Mac.
2. The Apple Developer Program, $99 a year.
3. `gamedeplayground-ios-xcode.zip` from the release: open it in Xcode, choose your team, and press Run.

## Signing later, when you sell the game

| System | What you need | Without it |
|---|---|---|
| Steam | $100 once per game | Not on Steam. No Windows signing needed there |
| Google Play | $25 once. Needs an `.aab` file, see the [research report](GAME_DEV_RESEARCH.md) | Players install the APK by hand |
| App Store, macOS | $99 a year | A warning on Mac, no iPhone app |
| Windows outside Steam | A code-signing certificate | A SmartScreen warning |
| itch.io | Free | |

!!! note "Choose the final app ID before publishing"
    It is `io.github.shonejj.gamedeplayground` now (in `game/export_presets.cfg`). Stores never let you change it after the first upload.
