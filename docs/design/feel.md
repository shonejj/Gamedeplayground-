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
- Other people move in every picture up to 70 m away, and further off as often as you can see it. Trees change from near to far without a jump.
- The browser version no longer waits for the graphics card in the middle of a picture. The game also draws a little less by itself when pictures come late.
- Skis follow the *rounded* snow, not each small ripple. That removed most of the shaking.
- The view follows on springs that never overshoot, one for each thing it does.
- The wing has real energy: diving gives speed, and speed gives height again.
- Whoever lands facing backwards swings round. Nobody ever flips in a single picture.

This prints how much the player shakes on the screen. On all four runs it is under half a pixel, 95 % of the time:

```bash
.tools/godot --headless --fixed-fps 60 --path game res://tests/measure.tscn -- smooth
```

## Walking and climbing

Nothing is a recorded animation. `people/stride.gd` says where every part of the body is at each moment of two steps, after how people really walk and run: walking, the hips swing over the standing leg like a pendulum on its head, running, they are highest in the air. Hips and shoulders turn against each other, so the head stays calm. `rider/gait.gd` puts the feet on the real ground, `rider/climbing.gd` does the same for hands and feet on a wall.

- A foot that stands does not move, not even a centimetre. Only then a body looks heavy.
- Steps get longer with speed more than quicker: 2.8 steps a second at 5 m/s, 3.1 at 8 m/s.
- On a wall a hand, the opposite foot, the other hand and the other foot let go in turns, so mostly three of them hold on.
- The cliffs you see are models that stick out of the height data by some metres. So `rider/holds.gd` follows a straight line to the stone that is drawn, and the hands reach for that.
- "Up" on the stick is up the wall, whatever the view does.

## Boards and sledges

- A board has one long edge. Changing it goes through a short flat moment, so it answers a little later than skis and then draws one clean line. Toe side stands tall, heel side sits down.
- The body stands sideways but the eyes go where it goes. After a half turn in the air the other foot is in front, and nothing jumps round.
- Slow and steep, nobody turns the nose downhill by themselves: the board slides on its edge to the side you point to.
- The powder surfer is only quicker where the snow is deep. That is a reason to leave the run.
- The sledge is there for laughing. Nobody else falls off theirs, they spin round with both arms up.

## Skating

Walk onto Mirror Lake and the skates go on by themselves, or come in slowly on skis. Skating has its own small set of rules in `rider/skating.gd`:

| You do | It does |
|---|---|
| Push the stick | Stride by stride up to 34 km/h, or 52 km/h with *faster* |
| Let go | Glide on for a long time |
| Pull back | Turn the blades across and stop within a few metres |
| Hold *trick* | Spin on one foot, as long as you like |
| Jump, then *trick* | Turn in the air: Toe Loop, Axel, Double Axel |
| Skate into the snow bank slowly | Slide along it. Faster, or keep pushing, and you hop over |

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
- The opening picture is there at once: night turns to morning on the mountain while a tiny skier draws a line down to the hut. How far the skier is shows how much is loaded. It fades into the live mountain behind the title, and the name stays where it is.
- The menu is the live mountain with one big button and a few round signs. It is the same for fingers, keys, mouse and pads, in wide and upright windows.
- The Windows, Linux and Android apps come with their shaders translated already ([Godot: shader baker](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html)). Before, the first start did that.
- The game remembers which picture quality a device manages, and starts with it. When it gets slow, it first draws a little less sharply, which nobody sees, and only then leaves things out. What cannot do 60 pictures a second gets an even 30.

### In the browser

Phones close a page that takes too much memory, so this is where most of the work went. Measured on the same machine, without a graphics card:

| | 0.3.0 | 0.4.0 |
|---|---|---|
| Engine to download and compile | 37 MB | 18 MB |
| Memory of the page | 632 MB | 436 MB |
| Of that, the game itself | 182 MB | 101 MB |
| Graphics programs to prepare before the start | 125 | 54 |
| Opened until ready | 24 s | 16 s |

- **A smaller engine.** `tools/engine` builds Godot without the parts this game does not use.
- **Nothing waits.** Our engine asks for all graphics programs at once and lets the browser prepare them side by side. The original waits for each one, and the page is frozen meanwhile.
- **Big pictures come one by one.** The first package holds tiny copies of the surface pictures. The real ones follow as files of their own and take their place: half as big ones for phones, full ones for computers once the game runs. They are kept, so the second visit loads nothing.
- **What the title does not show can wait.** Its graphics programs get ready while the title is up.
- **Music comes from the page.** The engine would unpack the whole piece into 45 MB first.
- **It comes back by itself.** When the browser takes the graphics away or closes the page, the game starts again in the same place with a lighter picture. After the third time in a row it waits for a tap.
- **Always the newest version.** Up to 0.3.0 a helper in the browser could go on showing the old game after a release. That helper is gone.

## The camera on the great mountain

It hangs behind and above the player, closer on foot than while skiing or gliding, and it sinks and looks up when the peaks ahead are high. Whoever stands still for a few seconds sees the whole land.
