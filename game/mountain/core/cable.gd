class_name Cable
## Ropes and wires. Collect as many as you like, then make one object of them.

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _spots := PackedVector2Array()
var _order := PackedInt32Array()


## A single rope through a list of points.
static func make(points: PackedVector3Array, radius: float, color: Color) -> MeshInstance3D:
	var cable := Cable.new()
	cable.add(points, radius)
	return cable.node(color)


## from, to: how far along the whole thing (0 to 1) this rope begins and ends, for shaders.
func add(points: PackedVector3Array, radius: float, from := 0.0, to := 1.0, sides := 5) -> void:
	var first := _verts.size()
	for i in points.size():
		var way := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := (
			way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
		)
		var up := side.cross(way).normalized()
		for k in sides:
			var a := TAU * k / sides
			var out := side * cos(a) + up * sin(a)
			_verts.append(points[i] + out * radius)
			_normals.append(out)
			_spots.append(
				Vector2(lerpf(from, to, float(i) / (points.size() - 1)), float(k) / sides)
			)
			if i > 0:
				var here := first + i * sides + k
				var beside := first + i * sides + (k + 1) % sides
				_order.append_array(
					[here - sides, here, beside - sides, beside - sides, here, beside]
				)


func node(color: Color, material: Material = null) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _spots
	arrays[Mesh.ARRAY_INDEX] = _order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material == null:
		var steel := ShaderMaterial.new()
		steel.shader = preload("res://mountain/places/rope.gdshader")
		var light := color.srgb_to_linear()
		steel.set_shader_parameter("tint", Vector3(light.r, light.g, light.b))
		steel.set_shader_parameter("shine", 0.3)
		material = steel
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # too thin: it would flicker
	return made
