class_name Pylons
## Puts up what stands still along a lift: towers, the wheels on top of them, and the cable.

## Heights of the models in tools/world/kit_lifts.py.
const TOWERS: Array[float] = [11.0, 15.0, 20.0, 27.0, 36.0, 48.0, 64.0, 86.0]
const POSTS: Array[float] = [9.0, 14.0, 20.0]
const HIGHEST_POST := 26.0  # beyond this the chairs need a lattice tower too
const HEAD := 1.05  # from the cable down to the top of a tower
const ROPE := {"cabin": 0.062, "chair": 0.045}


## Half the width of a tower on the ground, as in tools/world/ropeway.py.
static func foot(tall: float) -> float:
	return 0.95 + tall * 0.062


## The nearest of a few models, stretched a little to fit.
static func put_up(lift: Lift) -> void:
	var is_chair: bool = lift.plan.kind == "chair"
	var land := lift.land
	var track := lift.track
	var spots := {}
	var heads: Array[Transform3D] = []
	var turn := Basis.looking_at(track.way, Vector3.UP)
	for support: Dictionary in lift.plan.supports:
		if support.station != "":
			continue
		var q := (Land.vec(support.p) - track.middle(0.0)).dot(track.way)
		var top := track.middle(q)
		var tall := top.y - HEAD - float(support.ground)
		var is_post := is_chair and tall < HIGHEST_POST
		# On a slope the tower begins under its lowest leg.
		var half := 0.6 if is_post else foot(tall)
		var low := INF
		var legs: Array[Vector3] = []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var leg := top + turn * Vector3(corner.x * half, 0.0, corner.y * half)
			legs.append(leg)
			low = minf(low, land.height_at(leg.x, leg.z))
		tall = top.y - HEAD - low
		var sizes := POSTS if is_post else TOWERS
		var best := 0
		for i in sizes.size():
			if absf(log(tall / sizes[i])) < absf(log(tall / sizes[best])):
				best = i
		var id := ("post_%d" if is_post else "tower_%d") % best
		var stretched := turn.scaled_local(Vector3(1.0, tall / sizes[best], 1.0))
		var kind: Array[Transform3D] = spots.get_or_add(id, [] as Array[Transform3D])
		kind.append(Transform3D(stretched, Vector3(top.x, low, top.z)))
		# The wheels lie along the cable, however steep it is.
		var along := (track.middle(q + 2.0) - track.middle(q - 2.0)).normalized()
		heads.append(Transform3D(Basis.looking_at(along, Vector3.UP), top))
		if is_post:
			land.add_solid(Vector3(top.x, low, top.z), 0.9, top.y)
			continue
		for leg in legs:
			land.add_solid(leg, 0.6 + tall / 100.0, low + 8.0)
	for id: String in spots:
		Kit.many(lift, id, spots[id])
	Kit.many(lift, "head_chair" if is_chair else "head", heads, "sky")


## One rope all the way round, over the wheels at both ends.
static func string_cable(lift: Lift) -> void:
	var track := lift.track
	var line := PackedVector3Array()
	var when := 0.0
	while when < track.lap:
		line.append(track.at(when))
		when += lerpf(0.6, 0.9, track.free_at(when))
	line.append(track.at(0.0))
	var thick: float = ROPE[lift.plan.kind]
	var rope := Cable.make(line, thick, Color("23282f"))
	(rope.material_override as ShaderMaterial).set_shader_parameter("radius", thick)
	lift.add_child(rope)
