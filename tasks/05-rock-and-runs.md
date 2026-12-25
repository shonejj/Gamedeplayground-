# 05 · Rock with layers, and ski runs you can see from far away

**What the player said:** "Mountains and paths and everything else are not majestic enough and realistic enough."

**Today:** the shape is good (`tools/world/peaks.py`), the surface of very steep walls is still rather smooth close by, for example the
horn of the highest peak. Files: `land/rock.gdshaderinc` (used by ground, cliffs, far mountains, landmarks), `land/ground.gdshader`,
`land/far.gdshader`.

## Steps, each with a picture before and after

1. Views to use every time (find good places with `Land.places.pads`, write the numbers down here): the horn from 300 m, the horn from
   20 m, a cliff beside a run, the whole mountain from the village.
2. Read `rock_sample` and `rock_color`. Steep walls must be painted from the side, not from above, or they look like a stretched
   curtain. Check that this happens on every wall steeper than 50 degrees.
3. Layers: darker and lighter bands that follow `world.y`, bent a little by slow noise, 3 to 12 m thick, stronger on steep walls.
4. Ledges: snow where the surface is flatter than 40 degrees, also in small dents (use the direction from the bump texture).
5. Not the same everywhere: a very large, slow change of colour (400 m), warm grey here, bluish there.
6. Runs: `path.png` holds metres across and along a run. Fine lines along the run close by, a slightly brighter ribbon with soft
   darker edges that can still be seen from 1 km.
7. Count the `texture(` reads of the browser version before and after. It must not be more than before: leave out the small
   layer far away.
8. Look in all three renderers, then `tools/test.sh "world" "mountain world"`, then save with `feat: rock with layers and ledges, runs you can see from afar`.
