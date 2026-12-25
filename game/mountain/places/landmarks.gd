class_name Landmarks
extends Node3D
## The colossal things of this mountain: a ring of rock that holds the evening sun, a door of blue
## ice on the lake, and a waterfall that froze. tools/world/landmarks.py says where they stand.

const LOOK := preload("res://mountain/places/colossal.gdshader")
const FAR := 9000.0
const COLUMNS := 22  # of the frozen waterfall, across
const FALL_WIDTH := 36.0  # half of it
const FALL_STEP := 9.0  # metres down the wall from row to row

var land: Land

var _rock: ShaderMaterial
var _ice: ShaderMaterial


func _ready() -> void:
	_rock = _look(0.0, 0.0)
	_ice = _look(1.0, 0.0)
	var all: Dictionary = Land.places.landmarks
	_put("sun_gate", _rock, all.gate)
	_put("blue_door", _ice, all.door)
	_arch(all.gate, 4.6, 0.9, 3.5, -PI, PI)
	_arch(all.door, 4.4, 0.85, 0.2, 0.0, PI)
	_fall(all.falls)


func _look(ice: float, flow: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = LOOK
	made.set_shader_parameter("surface_tex", load(Kit.WORLD + "surface.png"))
	made.set_shader_parameter("rock_tex", load(Kit.WORLD + "rock.png"))
	made.set_shader_parameter("ice", ice)
	made.set_shader_parameter("flow", flow)
	return made


## A place is x, y, z, how far it is turned, and its size.
func _spot(place: Array) -> Transform3D:
	var turn := Basis(Vector3.UP, place[3]).scaled(Vector3.ONE * float(place[4]))
	return Transform3D(turn, Vector3(place[0], place[1], place[2]))


func _put(id: String, look: ShaderMaterial, place: Array) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Kit.mesh(id)
	node.material_override = look
	node.transform = _spot(place)
	node.visibility_range_end = FAR
	add_child(node)


## Solid all along the bow, so nobody flies through the stone. wide: its radius, thick: half of what
## the bow measures, high: its middle, all in the metres of the model.
func _arch(place: Array, wide: float, thick: float, high: float, from: float, to: float) -> void:
	var spot := _spot(place)
	var turn := Basis(Vector3.UP, place[3])
	for i in 28:
		var a := lerpf(from, to, i / 27.0)
		var p := spot * Vector3(cos(a) * wide, sin(a) * wide + high, 0.0)
		var r := thick * float(place[4]) * (1.0 + 0.7 * pow(0.5 - 0.5 * sin(a), 2.0))
		var half := Vector3(r, r, r * 1.3) * 0.75
		land.solids.add(Transform3D(turn, p), -half, half)


## A frozen waterfall: a curtain of long columns that lies on the wall exactly as the wall is.
func _fall(place: Array) -> void:
	var rim := Vector3(place[0], 0.0, place[2])
	var way := Vector3(place[3], 0.0, place[4])
	var across := way.cross(Vector3.UP)
	var rows: Array[float] = []
	var last := land.height_at(rim.x, rim.z)
	var walked := FALL_STEP
	for i in 400:
		var p := rim + way * i * 0.5
		var y := land.height_at(p.x, p.z)
		walked += Vector2(0.5, y - last).length()
		last = y
		while walked >= FALL_STEP and rows.size() < 130:
			walked -= FALL_STEP
			rows.append(i * 0.5)
	var points := PackedVector3Array()
	var shade := PackedVector2Array()
	var corners := PackedInt32Array()
	for r in rows.size():
		var t := r / float(rows.size() - 1)
		for c in COLUMNS + 1:
			var u := c / float(COLUMNS) * 2.0 - 1.0
			var wide := FALL_WIDTH * (0.45 + 0.55 * t + 0.10 * sin(t * 9.0))
			var p := rim + way * rows[r] + across * (u * wide + 5.0 * sin(t * 5.0))
			var column := absf(sin(u * 8.0 + 0.7 * sin(t * 6.0) + 1.1 * sin(u * 3.0)))
			var full := (1.0 - pow(absf(u), 4.0)) * (1.5 + 5.5 * column * (0.5 + 0.5 * t))
			full += (
				9.0 * smoothstep(0.86, 1.0, t) * (1.0 - u * u) - 1.5 * smoothstep(0.7, 1.0, absf(u))
			)
			points.append(
				Vector3(p.x, land.height_at(p.x, p.z), p.z) + way * full + Vector3.UP * full * 0.25
			)
			shade.append(Vector2(0.35 + 0.65 * column, 1.0))
	for r in rows.size() - 1:
		for c in COLUMNS:
			var i := r * (COLUMNS + 1) + c
			corners.append_array(
				[i, i + 1, i + COLUMNS + 1, i + 1, i + COLUMNS + 2, i + COLUMNS + 1]
			)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV2] = shade
	arrays[Mesh.ARRAY_INDEX] = corners
	var made := SurfaceTool.new()
	made.create_from_arrays(arrays)
	made.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = made.commit()
	node.material_override = _look(1.0, 1.0)
	node.visibility_range_end = 0.0
	add_child(node)
