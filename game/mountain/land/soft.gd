class_name Soft
## Soft things you can see through that stay where they are: smoke, mist, shafts of light and the
## shine of lamps. One shader draws them all, see air.gdshader.

enum { PLAIN, RING, PUFF, CLOUD, SHAFT, SMOKE, GLOW, PLUME }


static func look(kind: int, tint: Color) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = Weather.SOFT
	made.set_shader_parameter("kind", kind)
	made.set_shader_parameter("tint", tint)
	made.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	return made


## Squares at these spots, drawn place by place. The shader turns them towards the camera.
static func many(
	parent: Node3D, spots: Array[Transform3D], paint: ShaderMaterial, far: float
) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	for place in Kit.places(spots):
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = quad
		group.instance_count = place.size()
		for i in place.size():
			group.set_instance_transform(i, spots[place[i]])
		var node := MultiMeshInstance3D.new()
		node.multimesh = group
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = far
		node.extra_cull_margin = 16.0
		parent.add_child(node)
