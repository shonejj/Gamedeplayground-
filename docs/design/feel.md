# How it feels

What similar games do well, what Apple and the Godot makers advise, and what Powderwing took from it. Written for version 0.3, after the first players said: it stutters, I get stuck, I cannot get into the cable car, and it does not feel cozy.

## Learned from other games

| Game | What people like | In Powderwing |
|---|---|---|
| [Grand Mountain Adventure](https://toppluva.itch.io/grand-mountain-adventure) | An open mountain seen from above, played with a thumb, held sideways. Its [reviews](https://apps.apple.com/gb/app/id1468010739?l=en-gb) complain when the view turns quickly | The view turns slowly and only when you travel somewhere else for a while. Never by a jerk |
| [Lonely Mountains: Snow Riders](https://www.pcgamer.com/games/sports/lonely-mountains-snow-riders-review/) | Few buttons, and slopes wide enough to make your own way | Wide runs, marked with poles in the colour of how hard they are |
| [Alto's Odyssey](https://www.redbull.com/int-en/alto-odyssey-android) | Light and weather carry the mood, hardly any text | One hint at a time, and each only until you have done it |
| [A Short Hike](https://www.thegamer.com/a-short-hike-best-game/) | Climbing up and gliding down are fun without a goal | Climb anything, open the wing anywhere |

**Cozy** has a [useful definition](https://www.vice.com/en/article/cozy-games-yoshi-animal-crossing) from a group of game designers: *safety, abundance, softness*. So nothing here can hurt you or be lost, there is always another person, light or run to see, and shapes, sounds and movements are soft.

## Smooth movement

- The game moves in 60 fixed steps a second. Every picture is drawn **between** two steps, so a 120 Hz phone and a slow one both see even movement ([Godot: physics interpolation](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/index.html)).
- Skis follow the *rounded* snow, not each small ripple. That removed most of the shaking.
- The view follows on springs that never overshoot, one for each thing it does.
- The wing has real energy: diving gives speed, and speed gives height again.
- Whoever lands facing backwards swings round. Nobody ever flips in a single picture.

This prints how much the player shakes on the screen. On all four runs it is under half a pixel, 95 % of the time:

```bash
.tools/godot --headless --fixed-fps 60 --path game res://tests/measure.tscn -- smooth
```

## Fingers

After [Apple's advice for games](https://developer.apple.com/design/human-interface-guidelines/game-controls):

| Finger | Does |
|---|---|
| Left thumb anywhere | A stick appears under it, and comes along when the thumb goes further |
| Drag on the right | Look around. The view stays where you put it |
| Two fingers | Zoom |
| Flick up | Jump, and in the air open the wing |
| Flick sideways or down in the air | Spin, flip. Down under the wing folds it |
| Round buttons on the right | The same things, for those who like buttons better |

Menu buttons are at least as big as a fingertip. The game always lies on its side. iPhones do not let a web page [turn the screen](https://web-platform-dx.github.io/web-features-explorer/features/screen-orientation-lock/), so there the picture itself is turned when the phone is held upright.

## Never lost, never stuck

- A new game starts at the top of the first run, looking down it.
- Poles stand along both sides of every run, with arrow boards at the start and half way.
- Walk near a station and press one button: you go to the platform and step into the next car by yourself.
- If you push for seven seconds and get nowhere, a button offers to take you back to the last flag.
- On the map, tap any flag you have reached to go there.
- A program walks to 1,681 places on the mountain and tries to leave each one. It fails at one, at the outermost edge, and there the button helps.

## Other people

They ski their own lines, make way when you come up behind, wave when you pass. Run into somebody and both of you wobble, or fall if it was fast, then get up again. Villagers walk around the square, some with a sledge, and sit down for a hot drink.

## Light and mist on every device

Real light in the air (volumetric fog) needs Godot's biggest renderer, which browsers and phones do not have. So version 0.3 draws it another way, on every device: soft banks of mist in the gorge, over the lake and between the trees, shafts of light beside the runs, shadows of clouds that wander over the snow, a warm shine around lamps, and smoke from chimneys. All of it uses one shader, so it costs almost nothing to load.

## Quick to load, steady to run

- The mountain is stored ready to use, not worked out at the start.
- Browsers prepare each kind of material the first time it is drawn, and that is a hitch ([Godot: pipeline compilation](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html)). So the game shows every material once behind the loading picture.
- Only things near enough to see are drawn: people, poles, lamps and benches in groups of 130 m.
- Memory in the browser stays level: 182 MB for the game, the same after 660 pictures as at the start.
