# How it plays

What works today and what could come next. "Later" items are ideas in a sensible order, not promises.

More on movement, touch controls and mood: [How it feels](feel.md).

## On foot

**Works now:** walk, jump, climb any rock face, walk on station decks and stairs. Rope bridges sag and sway under you. Boots leave prints. The skis are on your back.

**Later:** resting spots with a view, hand-holds that make some walls quicker.

## Skis

**Works now:** steer by leaning, hold a tight turn to drift, tuck for speed. The snow matters: groomed runs are fast, deep snow is slow, ice is slippery. Skis cut real grooves that stay behind you, and their edges throw powder to the outside of the turn. Slalom gates and the poles along the runs bend and whip back. Trees and rocks stop you softly, and a brushed tree drops its snow. In a fall your body goes limp and tumbles.

**Measured:** the Long Ribbon is 1.8 km and takes about a minute and a half. Top speed on snow is 34 m/s (about 120 km/h).

## On the ice

**Works now:** Mirror Lake is a place of its own. Skates go on by themselves. There is a round rink with lamps, light strings and benches, a field with two goals and a puck you push with your feet, and a trail of ice lanterns around the lake. Eighteen others skate with you, and some of them spin. The map shows where it is.

**Later:** a hockey match with others, more lakes, evening on the ice.

## The wing

**Works now:** press jump in the air and it opens, press again and it folds. You hang under it on lines and swing out in turns, and it shivers when pulled hard. Dive for speed, brake to turn tightly. Warm air rising at seven sunny cliffs lifts you. Three lines of rings to follow.

**Later:** landing targets, stronger wind near the summit, a second wing that is faster but sinks more.

## Cable cars

**Works now:** a gondola with three stations and a chairlift with two. Cars really travel along the cable, so press one button near a station: you walk to the platform, the next car stops with its door open, you step in or sit down, and see the mountain pass by. Cars slow down in every station and go around the big wheel at the ends. They swing when they start, stop and roll over a pylon, but never into it. You can hop off anywhere and open the wing. Hold *faster* to shorten the ride (the full gondola takes less than a minute and a half).

**How it works:** one clock moves a whole lift. `track.gd` knows for each second of a round where a car is, how fast, and how it is turned, so no car can jump. The rider is drawn from the same clock as the car, which keeps both still on fast screens. The line itself is planned by `tools/world/ropeway.py`: it keeps the room of a swinging car free of ground, runs, houses and trees, and picks the pylons.

## Tricks and combos

Every different move in a row raises the multiplier. The same move twice counts for less, so mixing pays. A chain ends after about three seconds without a move, or when you fall.

| On snow | In the air | Under the wing |
|---|---|---|
| Powder Drift | Spin, 360 and up | Air Glide |
| Tree Whisker: pass a tree closely | Backflip | Low Pass: skim the ground |
| Flag Run: a slalom gate | Grab | Ring |
| High Five: pass another skier closely | Big Air | Smooth Landing |

On the ice there are Pirouette, Circle, Figure Eight, Goal, Round the Lake, and jumps from Toe Loop to Double Axel.

**Later:** a best chain for every run, shown on the map. New moves found in the world.

## Flags and rewards

**Works now:** fifteen flags, saved at once. Four flags unlock a second wing colour, eight a third. The pause menu takes you back to the last flag, and the map to any flag you have reached.

**Later:** small finds between the flags (snowmen, lost mittens, lookouts), skis and jackets to choose, little requests from people you meet.

## People

**Works now:** skiers who follow the runs, people standing at stations and in the village, skaters, eight paragliders: more than 400 in all. They have real bodies with joints, lean into their turns, make way, and wave when you pass. Run into somebody and you both wobble or fall, and get up again. In the village people stroll around the square, pull sledges and sit at the tables.

**Later:** races you can join, a ski school of tiny children in a line.

## Sky and snow

**Works now:** a low, warm winter sun, long shadows, shafts of light, mist in the gorge, over the lake and between the trees, clouds and their wandering shadows, falling snow, glitter, lamps, string lights and chimney smoke.

**Later:** evening with lit windows, night with a moon and torches, a snowstorm.

## Sound

**Works now:** skis sound different on groomed runs, in deep snow, on ice and in a hard turn. Skate blades hiss and bite with every stride. Wind grows with speed. The wing opens with a clap and flutters. Lifts hum and clack over pylons, birds sing in the woods, the village murmurs, and a cabin shuts all of it out.

**Later:** recorded sounds in place of the made ones, where they are better.

## Runs smoothly

The game measures its own speed. If pictures take too long, it gives up a little beauty in three steps: softer edges first, then the blur, then moving shadows and the broken stone of far cliffs. Phones start one step down.

## Saving

Everything is saved to one small file as soon as you reach a flag. Damaged files are refused without crashing.

!!! warning "Browser saves can disappear"
    Web saves live in the browser's own storage. Private windows and "clear site data" delete them.
