# 07 · A dog that comes along, birds, a hare

The dog was left out of 0.4.0 on purpose, to have the release sooner.

## The dog

1. Model: `tools/world/kit_dog.py` (copy the head of `kit_cosy.py`): a body, a head, four legs of two parts, a tail, a red scarf. Each part is
   its own model with its joint at 0, 0, 0, so it can be turned. Size: 0.6 m at the shoulder times `People.SIZE`.
2. `game/mountain/life/dog.gd`, `class_name Dog extends Node3D`, added in `mountain.tscn` beside `Crowd`. Four states: `FOLLOW` (3 m behind and
   to the side of the player, runs when further than 6 m), `SIT` (the player rests or stands for 4 seconds), `PLAY` (rolls in the snow
   while the player waits long), `RIDE` (sits in the cabin; it is simply put beside the player when a lift starts).
   When the player skis faster than 9 m/s, flies or climbs, the dog stays; when they stop, it comes from behind the camera.
3. Move it in `_physics_process`, draw it in between in `_process` (README, "How the game is built"). Height: `land.floor_at`. Keep out of walls
   with `land.touching(position, 0.3)`, the same way as `rider/passenger.gd` does in `_walk_around`.
4. Legs: two pairs that swing against each other, as fast as the way it goes; the paws must not slide (`people/stride.gd` shows how).
5. "Pet the dog": a `Thing` (see `places/thing.gd` and how `cosy_corners.gd` adds the bench). The player kneels (`pastime_poses.gd`), the tail wags.
6. Test `game/tests/dog_test.gd`: it follows for 60 m; never stands in a house; is there after a lift ride; can be petted; leaves nothing
   behind when the player jumps to a flag. Add `dog` to `tools/check.sh`.
7. A sheet: `tools/see.sh strip dog strip_dog run sit play pet`. **Good:** you would like to have this dog.

## Birds and a hare

- Birds: 12 black choughs in one `MultiMeshInstance3D`, flapping in the shader (copy how the wing of others flies in `life/crowd.gd`, `_fly`).
  They circle where warm air rises, so they show the player where to fly.
- Hare: sits near a wood, runs away when the player comes nearer than 15 m, leaves tracks (`snow_marks.gd`). At most two in the world.
