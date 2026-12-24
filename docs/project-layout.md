# How the project is organised

```text
game/                   the Godot project
  mountain/             Powderwing
    mountain.tscn       the start scene: connects all parts
    core/               saved progress, model loading, cable, quality steps
    land/               ground, trees and rocks, sky, snow and clouds
    rider/              movement, tricks, body, tracks, powder, camera
    lifts/              gondola and chairlift
    places/             flags and rings
    life/               the other people
    ui/                 title and pause, map, hints, touch buttons, font
    sound/              wind and ski sounds
    world/              the finished mountain (made by tools/world)
  core/sfx.gd           plays short sounds
  assets/               sounds and music, art of the earlier prototype
  tests/                play tests, pictures, film
  main, camera, characters, levels, ui, world
                        the earlier role-playing prototype
tools/world/            makes the mountain, models, surfaces, sounds
tools/                  setup, checks, export, release, film
docs/                   this website
.github/workflows/      checks, builds, releases, website
```

## Four ideas to know

**The mountain is made by a script.** `tools/world/land.py` holds the shape as numbers. `make_world.py` turns it into heights, runs, trees and lift lines in `game/mountain/world/`. Nothing there is edited by hand.

**No physics engine.** Snow, air and wing are a page of arithmetic each in `rider/rider.gd`. The ground answers one question, "how high is it here?", which is quick even on a phone.

**Drawn in big groups.** Nearly 13,000 trees are one kind of object drawn many times, and far ground uses fewer triangles. A typical picture takes 80 to 330 drawing steps, which is little.

**Almost no text.** `ui/hud.gd` shows one hint at a time, and each hint only until you have done it once.

## Common changes

| I want to... | Do this |
|---|---|
| Move or add a flag | Edit `FLAGS` in `tools/world/make_world.py`, then run it |
| Change a ski run or a peak | Edit `tools/world/land.py`, then run `make_world.py` |
| Change how skiing or flying feels | The constants at the top of `rider/rider.gd` |
| Change the view | The constants at the top of `rider/rider_camera.gd` |
| Change light, snowfall or clouds | `land/weather.gd` |
| Change a model or its colours | `tools/world/make_kit.py`, then run it |
| Add a trick | One `combo.add("Name", points)` line in `rider/rider.gd` |
