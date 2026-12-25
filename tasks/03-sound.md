# 03 · Every place sounds different

**What the player said:** "Ambience still needs improvement."

**Today:** `life/soundscape.gd` plays loops (wind, village, forest, lifts) and single sounds. All sounds are made by
`tools/world/make_sounds.py`, which loads every `tools/world/sound_*.py`. How to do it: `docs/realism.md`, part sound.

Good ideas from others, with links: [started/findings.md](started/findings.md).

## Steps

1. Read `soundscape.gd` from top to bottom. Write down which loops there are and what decides how loud each one is.
2. New file `tools/world/sound_air.py` (copy the head of `sound_cosy.py`). Make these loops, each 12 to 20 seconds, mono, with an end that
   fits its beginning: `air_summit` (thin high wind), `air_forest` (soft, dull, now and then wood creaking), `air_gorge` (low hum with
   drips), `air_lake` (nearly silent, far ice pings), `air_cloud` (muffled). And single sounds: `raven`, `ice_ping`, `snow_slide`
   (snow falling off a branch), `far_rumble`.
3. Make them, take them in, and listen: `tools/listen.sh build/listen` writes files to hear, and pictures of the sound.
   **Good:** no clicks, no hiss as loud as the loop itself, no clear repeating pattern.
4. In `soundscape.gd` work out five numbers from 0 to 1 for the place of the player: height above the valley (`Land.places.pads.crown`
   is the top), trees near (`forest`), inside the gorge (`Land.places.bridges`), on the ice (`land.is_ice(position)`). Let every loop's
   loudness follow its number softly (about 2 seconds). Never start or stop a loop with a jump.
5. Single sounds: one every 15 to 60 seconds, at random, 20 to 60 m away. Never two at a time.
6. Test in `game/tests/sound_test.gd`: put the player at the summit, in the forest, on the lake; after 4 seconds the right loop is the
   loudest; no loudness changes by more than 3 dB between two pictures. Add `sound` to `tools/check.sh`.
7. The download may grow by 1.5 MB at most: `ls -l game/mountain/sound | sort -k5 -n | tail`.
8. Save with `feat: every place on the mountain has its own sound`.

**Not allowed:** recordings from the internet. The player may send their own later.
