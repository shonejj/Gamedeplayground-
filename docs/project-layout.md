# How the project is organised

```text
game/                 the Godot project
  main/               start scene: draws the world as pixels
  core/               Game (progress, saving), Sfx, Effects
  camera/             camera rig and camera zones
  characters/         player, enemies, 8-direction sprites
  world/              blocks, pickups, campfire, elder, bushes
  world/defence/      tower-defence arena, beacon, tower pads
  levels/             one scene per area
  ui/                 bars, messages, pause menu, touch controls
  assets/             generated art and sound (do not edit by hand)
  tests/              play tests and the screenshot maker
art/models/           3D models that the sprites are made from
tools/                asset makers, setup, checks, export, release
docs/                 this website
.github/workflows/    checks, builds, releases, website
```

## Three ideas to know

**Pixels.** `main/main.gd` draws the 3D world at low resolution and scales it by a whole number, so every game pixel is a perfect square on any screen. 32 pixels are 1 metre.

**Camera zones.** A `CameraZone` is a box you place in a level. When the player walks in, the camera moves to that zone's angle, tilt and closeness. Tick **Side On** and the area plays like a 2D platformer.

**Sprites that know the angle.** A `DirectionalSprite` picks one of 8 drawn directions by comparing where the character faces with where the camera is. Characters stay correct from every angle.

## Common changes

| I want to... | Do this |
|---|---|
| Build a new area | Copy `levels/first_steps.tscn`, then add `Block`, `CameraZone` and `EnemySpawn` nodes |
| Add an enemy type | Duplicate `characters/enemies/slime.tscn`, change the sheet name and the numbers |
| Change how the hero moves | Select **Player** in the level and edit the values in the inspector |
| Change the waves | Select **Defence** in the level and edit **Waves**. Move the markers under **Route** to change the path |
| Change the story text | Select **Elder** in the level |
| Add something to use | Extend `world/interactable.gd`: one function for the prompt, one for what happens |
