# 06 · Known small faults

Each one is a short job of its own. Fix one, test it, save it, take it off this list.

| What you see | Where to begin | How you know it is fixed |
|---|---|---|
| Skiing slowly at the foot of a very steep slope (about 43°), the hands tremble | `rider/body.gd`, arms while skiing; the steepness jumps between two values. Let it follow softly, as `_shaken` does | A strip of the place, and a test: no hand moves more than 4 cm between two pictures |
| Climbing rock, the upper hand reaches only a little above the head | `rider/climbing.gd`: `HAND_HOME`, `ARM`, `SHOULDER`. A longer reach alone pulls hands or feet off the wall, so the body has to move up first | `tools/test.sh "legs wall"` still passes; the strip `tools/see.sh strip rock strip_legs rock` shows a stretched arm |
| The frozen waterfall (Silent Falls) has a ragged edge on its left side that hangs in the air | `tools/world/landmarks.py`, the part for the waterfall: end the sheet where it leaves the rock | `tools/see.sh view falls "-130,-820,10,-196,-930,50"` |
| Things between the camera and the player are cut out with a pattern of dots, for example a parasol on the lake | `core/built.gdshader`, `land/tree.gdshader`: `grid < open * 1.1`. Finer dots, or let it become see-through more slowly | `tools/see.sh play lake lake`, and it looks calm while the camera moves |
| The names under the round buttons of the title (Ride, Controls, Settings) are hard to read on white snow | `ui/menu.gd`: a dark, soft outline (`font_outline_color`, `outline_size`) | `tools/see.sh play title title` |
| Climbing from Highdeck to the Crown Summit takes more than 8 minutes even with Shift | A third lift from Highdeck to Windy Saddle: `LIFTS` in `tools/world/make_world.py`, places in `land.py` | `tools/test.sh "lift"`, `check_world.py` 0 problems |
| On a ride with the cable car the camera jumps once by about 30 pixels | `rider/rider_camera.gd`, where it changes between walking and riding | `measure.tscn -- smooth` (README): the last number of `view` in the line `ride` is below 5 |
| With the phone renderer a tall orange streak of light stands in the middle of the village, at the lit tree | `places/`: the string lights and the star, their glow; `core/quality.gd` | `RENDERER=mobile tools/see.sh play v village` shows no streak |
| The far sea of clouds shows faint dashes where one looks across it at a shallow angle | `land/cloud_sea.gdshader`: more steps far away, or a softer mip for `heap` | `tools/see.sh view c far gorge` |
| One house of the village found no room and is left out | `tools/world/placing.py`; the place is at 17, 792 | `make_world.py` prints 26 houses, `check_world.py` 0 problems |
| `docs/design/feel.md` says nothing about the camera of the great mountain | `rider/rider_camera.gd`, the constants at the top | Two sentences are enough |

## Things only the player can tell

Nobody here has a real phone or graphics card. Ask the player, one question at a time:

1. Which device and browser, and does the game start? How many seconds until you can move?
2. Is it smooth while skiing fast through a wood?
3. Does it ever stop or reload by itself? What did you do just before?

What to try when it is slow: `core/quality.gd` (levels 0 to 3; `?look=3` behind the web address forces the lightest one).
