# How the project is organised

```text
game/                   the Godot project
  mountain/             Powderwing
    loading.tscn        the first scene: the opening picture while everything loads
    mountain.tscn       the game: connects all parts
    core/               saved progress, model loading, cable, quality steps, colours of buildings
    land/               ground, trees, rocks, sky, light and mist, marks in the snow
    rider/              movement, tricks, poses, powder, camera
    people/             skeletons, springs, falling, clothes
    lifts/              gondola and chairlift
    places/             flags, slalom gates, rope bridges, rings
    life/               the other people, the lines they ski, and everything you hear
    ui/                 title and pause, map, hints, touch buttons, font
    sound/              skis, wind, wing, lifts, birds, steps
    world/              the finished mountain (made by tools/world)
    web/                the page around the browser version: loading, music, coming back after trouble
  core/sfx.gd           plays short sounds
  assets/               sounds and music, art of the earlier prototype
  tests/                play tests, pictures, film, sound recording
  main, camera, characters, levels, ui, world
                        the earlier role-playing prototype (not part of the finished game files)
tools/world/            makes the mountain, models, surfaces, sounds
tools/engine/           the small engine of the browser version, and how to build it
tools/                  setup, checks, export, release, film
docs/                   this website
tasks/                  what is still to do, step by step, with work that has been started
.github/workflows/      checks, builds, releases, website
```

## Five ideas to know

**The mountain is made by a script.** `tools/world/land.py` holds the shape as numbers. `make_world.py` turns it into heights, runs, trees and lift lines in `game/mountain/world/`. Nothing there is edited by hand.

**Its own small physics.** Snow, air, wing and ice are a page of arithmetic each in `rider/`. Things that bend or swing (gates, ropes, cabins, arms, a falling body) are springs and joined points in `people/spring.gd`, `people/tumble.gd` and `places/`. The ground answers one question, "how high is it here?". All of this together takes about 1 ms per picture, which is quick even on a phone.

**Drawn in big groups.** Nearly 37,000 trees are drawn in a few big batches, the far ones as pictures, and far ground uses fewer triangles. A typical picture has 400,000 to 1.2 million triangles in 200 to 800 drawing steps.

**One look for all systems.** Computers use the Forward+ renderer, phones Mobile, browsers Compatibility. The shaders are the same. `land/light.gdshaderinc` and `core/color.gdshaderinc` make up for what the browser renderer does differently, so all three match.

**Almost no text.** `ui/hud.gd` shows one hint at a time, and each hint only until you have done it once.

## Common changes

| I want to... | Do this |
|---|---|
| Move or add a flag | Edit `FLAGS` in `tools/world/make_world.py`, then run it |
| Change a ski run or a peak | Edit `tools/world/land.py` (runs) or `peaks.py` (peaks), then run `make_world.py` |
| Change how skiing or flying feels | The constants at the top of `rider/skiing.gd` and `rider/flight.gd` |
| Change a snowboard or sledge, or add another thing to ride on | The numbers in `rider/gear.gd`, how it looks in `rider/ride_poses.gd` and `rider/sledge_poses.gd`, models in `tools/world/kit_boards.py`. Then take new pictures for the choice with `tests/gear_pictures.gd` |
| Change how skating feels | The constants at the top of `rider/skating.gd` |
| Change the view | The constants at the top of `rider/rider_camera.gd` |
| Change light, mist, snowfall or clouds | `land/weather.gd` |
| Change a building | `tools/world/make_kit.py`, then run it |
| Change a station, car or pylon | `tools/world/kit_lifts.py`, then run `make_kit.py` |
| Change clothes or bodies | `tools/world/make_people.py`, then run it |
| Change how a person moves | `rider/body.gd` for the player, `people/people.gd` for everyone else |
| Change how people walk or run | The curves in `people/stride.gd` |
| Change how climbing feels | The constants at the top of `rider/ascent.gd` |
| Change how loud something is | `life/soundscape.gd`, then listen with `tools/listen.sh build/listen` |
| Add a trick | One `combo.add("Name", points)` line, for example in `rider/feats.gd` |
