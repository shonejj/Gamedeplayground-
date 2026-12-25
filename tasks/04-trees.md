# 04 · Better trees

**What the player said:** "Trees are not right, fix them as well."

**Today:** near trees are real branches (`land/tree.gdshader`, `world/trees.glb` from `tools/world/make_trees.py`), far ones are pictures
(`land/tree_far.gdshader`, `world/firs.png`). `land/forest.gd` decides which one is drawn; `BRANCHES` in `core/quality.gd` says from
where. When a tree changes, its colour and outline jump: far ones are about 25 of 255 steps darker and greener.

## Steps

1. Prove it: a picture of the same trees near and far. `tools/see.sh view trees_before "-200,900,3,-160,860,4"` once with
   `BRANCHES` as it is, once with all its numbers at 0 (only pictures). Put `BRANCHES` back afterwards.
2. In `make_trees.py` find where `firs.png` is made. Make the pictures from **the same** branches, the same snow and the same colours as
   `trees.glb`: colour, direction of the surface, and shade, from 8 sides and from above (the camera looks down).
3. In `tree_far.gdshader` use the same light as `tree.gdshader`: same `sunlight(...)`, same shade from inside the tree, same `through_clouds`.
   Copy the lines instead of inventing new ones.
4. Soft change: over 12 m both are drawn, each with a pattern of holes that fit together (`fades` in `tree.gdshader` does it already;
   the far one needs the opposite pattern).
5. Measure: mean colour of the same trees near and far (Python with PIL). Less than 8 steps apart in red, green and blue.
6. Shapes: real mountain firs are narrow, with branches hanging down under cushions of snow and nearly black undersides. At least five
   kinds: young, tall narrow, broad old, leaning, completely covered at the tree line. Same number of triangles as now or fewer.
7. Pictures: a wood from close by, from 60 m above, from far away, against the light. **Good:** no dark blobs, no shimmering dots, you
   cannot tell where near ends and far begins.
8. Run `tools/test.sh "mountain trees" "feel ways" "soft" "overlap"`, then `measure.tscn -- cost`, then save with
   `feat: snow-laden trees that look the same from near and far`.
