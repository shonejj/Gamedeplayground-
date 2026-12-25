# Realistic look, movement and sound

What makes the picture look real, how this project does it, and which tools can make more of it. Checked in December 2026.

## What was needed, and what the game does

| You see | How it is done here | Learned from |
|---|---|---|
| Sunlight in the air, haze between ridges | Volumetric fog near you, cheap distance haze far away, mist that drifts in the gorge | [Godot: volumetric fog](https://docs.godotengine.org/en/4.8/tutorials/3d/volumetric_fog.html) |
| Long blue shadows everywhere | Real moving shadows up to 420 m on a computer, closer on phones and in the browser. Further away the shade of the mountain itself is worked out once and stored | [Realistic lighting in Godot 4](https://forum.godotengine.org/t/tutorial-realistic-lighting-in-godot-4/87219) |
| Snow that is not just white | Wind ripples, blue shade, light thrown back from sunny slopes, grains that flash as you pass | [Detailed snow shader](https://80.lv/articles/setting-up-a-detailed-snow-shader-in-unreal-engine-5) |
| Tracks that stay | Every ski and boot presses into a hidden picture of the ground, 144 m wide. The ground turns it into grooves with ridges | [Batman: Arkham Origins talk](https://www.gdcvault.com/play/1020177/Deformable-Snow-Rendering-in-Batman), [Rise of the Tomb Raider chapter](https://www.taylorfrancis.com/books/9780203705179/chapters/10.1201/b22483-18) |
| Nearly 37,000 firs with needles | Branches are photographed from modelled needles. Far trees are pictures taken from 32 directions | [GPU Gems 3, chapter 4](https://developer.nvidia.com/gpugems/GPUGems3/gpugems3_ch04.html), [forest of impostors](https://discourse.threejs.org/t/a-forest-of-octahedral-impostors/85735) |
| Cliffs with ledges | Eight modelled cliffs of upright blocks and four boulders, turned and mixed, placed by script where the ground is steep: a few great buttresses first, then smaller walls between them. Their cracks and grain come from scans of a real cliff. Every face knows how far away its edge is, so edges are worn and snow lies thick in the middle and thin at the rim | |
| Snow on roofs, rails and rocks | Each surface knows how open it is to the sky, and collects snow there | |

### People

The body, its joints and the way skin follows bones come from [MakeHuman](https://extensions.blender.org/add-ons/mpfb/), which gives its human models away for any use (CC0). Clothes are grown from that body, with folds, and photographed onto a light model.

More than 400 people are out on the mountain: skiers on the runs, groups at the stations and in the village, skaters, paragliders. Only those in view are drawn. Other skiers follow a line with round bends, because a path with corners leaves tracks no ski could cut.

Nobody plays a recorded animation. Each picture, the code asks: where are the skis, how hard is the turn, how fast is the ground coming? Knees, hips, back, arms and head follow from the answers, and springs make them arrive a moment late, as real bodies do. In a fall the body goes limp and tumbles.

### Things that react

| Thing | What it does |
|---|---|
| Slalom gates | Bend when hit, whip back and swing out |
| Rope bridges | Sag under you, sway in the wind and with your steps |
| Cable cars and chairs | Swing when they start, stop, pass a pylon or when you step in |
| Trees | Shake and drop their snow when you brush them |
| Wing | Leans, breathes and shivers with the pull on its lines |
| Powder | Thrown by the edge of the ski, sideways or straight, and drifts off with the wind |

### Sound

There are no recordings yet ([how to add some](#real-recordings)). `tools/world/make_sounds.py` builds 64 sounds from numbers.

- Snow is thousands of ice bridges breaking one after another, so a ski or a boot is made from thousands of tiny knocks (Perry Cook, *Modeling Bill's Gait*, 2002).
- Twelve sounds run all the time: gliding, deep snow, carving, scraping on ice, skate blades, wind, rushing air, whistle, flutter of the wing, motor, forest, village. Only their loudness and pitch change, so nothing ever cuts in. Racing games use the same method, and so did the skiing game [SNOW](https://gameinformer.com/games/snow/b/playstation4/archive/2014/10/09/poppermost-wants-its-skiing-game-snow-to-sound-like-cutting-through-fresh-powder-.aspx).
- Inside a cabin the outside world gets dull.

## What to use to generate pictures like the references

A picture from an AI is one finished view. It cannot be walked around in, so it is a **target to aim at**, not something to put into the game. Use it for ideas, key art, the store page and icons.

| Tool | Good for | May I sell the result? | Checked |
|---|---|---|---|
| Google Gemini (Nano Banana) | Quick scenes, changing one thing in an existing picture. The small star in the corner of your two pictures looks like its mark | Google's API terms say it does not claim ownership of results. You are responsible for how you use them. On the free service your pictures may be used to improve Google's products, so do not upload private ones | [Terms](https://ai.google.dev/gemini-api/terms), through a search only |
| Adobe Firefly | The careful choice for a store page | Yes with paid plans, some with legal protection | [Comparison](https://terms.law/Demand-Letters/Guides/ai-tools-commercial-rights-comparison.html), search only |
| Midjourney | Mood and style | Yes with a paid plan. Companies above $1M a year need a higher one | [Comparison](https://licenseorg.com/blog/ai-commercial-use-guide-2026), search only |
| FLUX.2 klein 4B on your own computer | Free, private, any number of pictures | Yes, Apache 2.0 | See [tools](tools.md#on-your-own-computer-free-private) |

A prompt that describes this game: *"High oblique view from a drone over a huge alpine ski mountain, tiny skiers with long blue shadows, low winter sun from behind, carved tracks in powder, grey cliffs, snow-laden firs, gondolas on lattice pylons, wooden station, hazy layered peaks, photographic, 85 mm"*.

### 3D models from a picture

Useful for single props, such as a sledge, a sign or a snow groomer. Results need cleaning before use.

| Tool | Free version | Paid version |
|---|---|---|
| Meshy | You must name the maker (CC BY 4.0) | Yours to use |
| Tripo | Not for sale | May be sold |
| Hunyuan3D 2.1 (own computer) | Own licence: **not** valid in the EU, UK and South Korea | |

Compared by [cinevva](https://app.cinevva.com/guides/ai-3d-model-generators), [oryn.dev](https://oryn.dev/blog/meshy-vs-tripo) and [Metacreations](https://metacreations.com/3d/hunyuan3d-review/). Read the maker's own terms before you sell anything.

### Real recordings

**Surfaces: done.** Rock, timber, stone walls, concrete, steel, paint and shingles are scans of the real thing from [Poly Haven](https://polyhaven.com), free for any use ([credits](credits.md)). [ambientCG](https://ambientcg.com) has more.

**Sound: the next step, and it needs you.** [BigSoundBank](https://bigsoundbank.com) gives its recordings away for any use, including sale (CC0). It asks that people download them, not programs. So:

1. Make a free account there and press the heart on each page below.
2. In your account, choose *Download favorites* and WAV. You get one zip.
3. Give the zip to Claude, or put the files into the game yourself.

| For | Recordings (each page checked: free, CC0) |
|---|---|
| Boots in snow | [1](https://bigsoundbank.com/s0208.html), [2](https://bigsoundbank.com/s2890.html), [3](https://bigsoundbank.com/s3363.html) |
| Boots on station decks and bridges | [1](https://bigsoundbank.com/s1515.html), [2](https://bigsoundbank.com/s1516.html), [3](https://bigsoundbank.com/s1517.html) |
| Wind, and its whistle at the summit | [strong 1](https://bigsoundbank.com/s0152.html), [strong 2](https://bigsoundbank.com/s0153.html), [whistle 1](https://bigsoundbank.com/s0147.html), [whistle 2](https://bigsoundbank.com/s0155.html) |
| Forest | [wind in the trees](https://bigsoundbank.com/s0904.html), [stronger](https://bigsoundbank.com/s1450.html) |
| Quiet mountain air | [mountain in the evening](https://bigsoundbank.com/s3203.html) |
| People at the stations | [1](https://bigsoundbank.com/s3515.html), [2](https://bigsoundbank.com/s3516.html) |
| Cloth of the wing and the flags | [1](https://bigsoundbank.com/s1632.html), [2](https://bigsoundbank.com/s1633.html) |
| Lift motor | [electric winch](https://bigsoundbank.com/s0708.html) |
| Black birds of the summit | [1](https://bigsoundbank.com/s3461.html), [2](https://bigsoundbank.com/s3463.html) |

It has no recording of skis. [Freesound](https://freesound.org) has some: search for *ski*, choose the licence *Creative Commons 0*. That site needs a free account too, and also does not want programs to download.

### Rules of the stores

Steam asks you to declare AI-made content that players see or hear. Helpers used only while working do not count ([PC Gamer](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/), [VGC](https://www.videogameschronicle.com/news/valve-has-significantly-rewritten-steams-rules-for-how-developers-much-disclose-ai-use)).

## How close is it?

Closer than before, but a picture that took a computer a minute to paint will always hold more than one drawn 60 times a second. What still separates the game from the references:

| In the pictures | In the game |
|---|---|
| Photographed everything | Rock, timber and stone are scans of real ones. Snow, trees and clothes are painted by formulas |
| Every fold of a jacket | Folds up to about 1 cm |

## More to read

- Which renderer can do what: [Godot: renderers](https://docs.godotengine.org/en/latest/tutorials/rendering/renderers.html), [differences between them](https://forum.godotengine.org/t/how-to-minimize-the-visual-difference-between-rendering-backends/57945)
- Legs that find the ground: [inverse kinematics in Godot](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- Snow and trees in depth: [Reynolds, PhD thesis](https://ueaeprints.uea.ac.uk/id/eprint/53359/1/Daniel_Reynolds_3690326_-_PhD_Thesis_-_Real-Time_Rendering_and_Simulation_of_Trees_and_Snow_-_2015.pdf), [Deformable snow, bachelor thesis](https://uko.opus.hbz-nrw.de/files/1928/Bachelor.pdf)
- Recording winter: [A Sound Effect](https://asoundeffect.com/recording-and-designing-the-winter-sound-effects-for-snow/)
