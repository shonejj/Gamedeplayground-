class_name Haze
extends Node3D
## Light and mist you can see in the air on every device: banks of mist in hollows, in the gorge and
## on the lake, and shafts of sunlight falling between the trees beside the runs.

const LONG := 30.0  # of a shaft of light, in metres
const VALLEY := 48  # so many banks lie in the woods

var land: Land

var _light := Node3D.new()


func _ready() -> void:
	_add_mist()
	add_child(_light)
	_add_light()


func set_rich(on: bool) -> void:
	_light.visible = on


func _add_mist() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 8
	var spots: Array[Transform3D] = []
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		# The full renderer has real fog in the gorge.
		for bank: Array in Land.places.mist:
			spots.append(_bank(Land.vec(bank) + Vector3.DOWN * 14.0, 105.0, 42.0))
	var lake: Array = Land.places.lake
	for i in 7:
		var a := i * TAU / 7.0
		var out: float = lake[2] * random.randf_range(0.55, 0.95)
		var at := Vector3(lake[0] + cos(a) * out, lake[3] + 5.0, lake[1] + sin(a) * out)
		spots.append(_bank(at, 46.0, 9.0))
	var found := 0
	for i in 6000:
		if found >= VALLEY:
			break
		var x := random.randf_range(-1800.0, 1800.0)
		var z := random.randf_range(-900.0, 1800.0)
		var here := land.height_at(x, z)
		if here > 850.0 or land.touching(Vector3(x, here, z), 6.0) == Vector4.ZERO:
			continue
		var around := 0.0
		for k in 6:
			around += (
				land.height_at(x + cos(k * TAU / 6.0) * 70.0, z + sin(k * TAU / 6.0) * 70.0) / 6.0
			)
		if around - here > 5.0:
			found += 1
			spots.append(_bank(Vector3(x, here + 9.0, z), random.randf_range(40.0, 64.0), 16.0))
	var look := Soft.look(Soft.CLOUD, Color(1, 1, 1, 0.9))
	look.set_shader_parameter("puff", Weather.PUFF)
	look.set_shader_parameter("dim", Color(0.80, 0.87, 0.96))
	look.set_shader_parameter("bright", Color(1.0, 0.965, 0.91))
	look.set_shader_parameter("shy", 0.32)
	look.set_shader_parameter("softness", 0.12)
	look.set_shader_parameter("drift", 0.12)
	Soft.many(self, spots, look, 1500.0)


func _bank(at: Vector3, wide: float, high: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(wide, high, wide)), at)


func _add_light() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 21
	var to_sun := Land.vec(Land.places.to_sun).normalized()
	var aside := (to_sun * Vector3(1, 0, 1)).normalized()
	var spots: Array[Transform3D] = []
	for run: Array in Land.places.runs.values():
		for i in range(2, run.size() - 2, 2):
			var middle := Land.vec(run[i])
			# From the run towards the sun until there are trees: light falls through them here.
			for step in range(14, 56, 6):
				var edge := middle + aside * step
				edge.y = land.height_at(edge.x, edge.z)
				if land.touching(edge, 2.5) == Vector4.ZERO:
					continue
				for k in random.randi_range(2, 4):
					var foot := edge - aside * random.randf_range(2.0, 9.0)
					foot += aside.cross(Vector3.UP) * random.randf_range(-9.0, 9.0)
					foot.y = land.height_at(foot.x, foot.z)
					var wide := random.randf_range(0.6, 2.0)
					# Its middle is half way up, and the square is two units high.
					var turn := Basis(
						aside * wide, to_sun * LONG / 2.0, aside.cross(Vector3.UP) * wide
					)
					spots.append(Transform3D(turn, foot + to_sun * LONG * 0.45))
				break
	var look := Soft.look(Soft.SHAFT, Color(1.0, 0.93, 0.78, 0.34))
	look.set_shader_parameter("puff", Weather.PUFF)
	Soft.many(_light, spots, look, 230.0)
