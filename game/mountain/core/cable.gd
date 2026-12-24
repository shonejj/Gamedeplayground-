class_name Cable
## A thin rope through a list of points.


static func make(
	points: PackedVector3Array, radius: float, color: Color, sides := 4
) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	for i in points.size():
		var way := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
		var side := (
			way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
		)
		var up := side.cross(way).normalized()
		for k in sides:
			var a := TAU * k / sides
			var out := side * cos(a) + up * sin(a)
			verts.append(points[i] + out * radius)
			normals.append(out)
			if i > 0:
				var here := i * sides + k
				var beside := i * sides + (k + 1) % sides
				order.append_array(
					[here - sides, here, beside - sides, beside - sides, here, beside]
				)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # too thin: it would only flicker
	return node
