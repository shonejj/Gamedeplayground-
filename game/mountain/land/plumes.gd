class_name Plumes
extends Node3D
## Snow that gusts blow off high crests. It can be seen from the other end of the mountain. Where
## the crests are comes from the heights, so it fits whatever mountain there is.

const HIGHEST := 60  # so many near, and as many on the mountains around
const NEAR_STEP := 5  # look at every so many points of the ground
const FAR_STEP := 3

var land: Land


func _ready() -> void:
	var spots: Array[Transform3D] = []
	var crown: float = Land.places.pads.crown[1]
	_find(spots, "height.bin", Land.COUNT, Land.HALF, NEAR_STEP, crown * 0.42)
	_find(spots, "far_height.bin", Land.FAR_COUNT, Land.FAR_HALF, FAR_STEP, crown * 0.75)
	var look := Soft.look(Soft.PLUME, Color(1.0, 1.0, 1.0, 0.85))
	look.set_shader_parameter("puff", load("res://mountain/world/clouds.png"))
	look.set_shader_parameter("dim", Color(0.72, 0.80, 0.93))
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.subdivide_width = 6
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = quad
	group.instance_count = spots.size()
	for i in spots.size():
		group.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Points higher than what lies up and down the wind from them: there the wind leaves the ground.
func _find(
	spots: Array[Transform3D], file: String, count: int, half: float, step: int, lowest: float
) -> void:
	var heights := Land.read_floats(file, count * count)
	var cell := 2.0 * half / (count - 1)
	var ahead := Vector2i((Wind.WAY * step * 1.6).round())
	var found: Array[Vector4] = []
	for row in range(step * 3, count - step * 3, step):
		for col in range(step * 3, count - step * 3, step):
			var here := heights[row * count + col]
			if here < lowest:
				continue
			var x := col * cell - half
			var z := row * cell - half
			if half > Land.HALF and maxf(absf(x), absf(z)) < Land.HALF:
				continue
			var off := ahead.y * count + ahead.x
			var drop := here - heights[row * count + col + off]
			var rise := here - heights[row * count + col - off]
			if drop > cell * step * 0.7 and rise > 0.0:
				found.append(Vector4(x, here, z, here + drop * 3.0))
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	var apart := cell * step * 4.0
	var added := 0
	for spot in found:
		if added >= HIGHEST:
			break
		var at := Vector3(spot.x, spot.y, spot.z)
		if spots.any(func(other: Transform3D) -> bool: return other.origin.distance_to(at) < apart):
			continue
		var long := (70.0 if half <= Land.HALF else 240.0) * (0.7 + 0.6 * fposmod(at.x * 0.37, 1.0))
		var way := Vector3(Wind.WAY.x, 0.10, Wind.WAY.y) * long
		var up := Vector3.UP * long * 0.30
		spots.append(Transform3D(Basis(way, up, Vector3.BACK), at + way * 0.97))
		added += 1
