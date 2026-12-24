class_name WarmUp
extends Node3D
## Draws one small copy of everything in front of the camera, behind the loading picture.
##
## The graphics driver translates each kind of surface when it is first drawn, which takes a while.
## A browser cannot prepare that earlier, so a run would stumble when something new comes into view.

const AWAY := 6.0
const COLUMNS := 14
const AT_ONCE := 6  # so many new things in each picture, so the loading bar keeps moving
const LAYER := 1 << 18  # the camera sees nothing else meanwhile

var _camera: Camera3D
var _sees := 0
var _shown := 0


## Call it with the finished game, show_more() before each picture until all is out, then finish().
static func of(game: Node, camera: Camera3D) -> WarmUp:
	var all := WarmUp.new()
	var seen := {}
	for node in game.find_children("*", "GeometryInstance3D", true, false):
		var key := _kind(node)
		if key == "" or key in seen:
			continue
		seen[key] = true
		all.add_child(_sample(node))
	var i := 0
	for sample: Node3D in all.get_children():
		sample.position = Vector3(i % COLUMNS - COLUMNS / 2.0, i / COLUMNS - 2.0, 0.0) * 0.4
		sample.scale = Vector3.ONE * 0.05
		sample.visible = false
		i += 1
	all._camera = camera
	all._sees = camera.cull_mask
	camera.cull_mask = LAYER
	camera.add_child(all)
	all.position = Vector3(0.0, 0.0, -AWAY)
	return all


## Brings out the next few things to draw. Returns which part of the work is behind it, up to 1.
func show_more() -> float:
	for i in AT_ONCE:
		if _shown < get_child_count():
			(get_child(_shown) as Node3D).visible = true
			_shown += 1
	return float(_shown) / maxi(get_child_count(), 1)


func finish() -> void:
	_camera.cull_mask = _sees
	queue_free()


## Things with the same answer look alike to the driver.
static func _kind(node: GeometryInstance3D) -> String:
	var parts := [node.get_class(), node.cast_shadow]
	var mesh := _mesh_of(node)
	if mesh == null or mesh.get_surface_count() == 0:
		return ""
	for i in mesh.get_surface_count():
		var look := (
			node.material_override if node.material_override else mesh.surface_get_material(i)
		)
		if node is MeshInstance3D and node.material_override == null:
			look = (node as MeshInstance3D).get_active_material(i)
		parts.append(look.get_instance_id() if look else 0)
		if mesh is ArrayMesh:
			parts.append((mesh as ArrayMesh).surface_get_format(i))
	if node is MultiMeshInstance3D:
		var group := (node as MultiMeshInstance3D).multimesh
		parts.append_array([group.use_colors, group.use_custom_data])
	if node is GPUParticles3D:
		parts.append((node as GPUParticles3D).process_material.get_instance_id())
	return str(parts)


static func _mesh_of(node: GeometryInstance3D) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	if node is MultiMeshInstance3D:
		var group := (node as MultiMeshInstance3D).multimesh
		return group.mesh if group else null
	if node is GPUParticles3D:
		return (node as GPUParticles3D).draw_pass_1
	return null


static func _sample(node: GeometryInstance3D) -> GeometryInstance3D:
	var made: GeometryInstance3D
	if node is MultiMeshInstance3D:
		var like := (node as MultiMeshInstance3D).multimesh
		var group := MultiMesh.new()
		group.transform_format = like.transform_format
		group.use_colors = like.use_colors
		group.use_custom_data = like.use_custom_data
		group.mesh = like.mesh
		group.instance_count = 1
		group.set_instance_transform(0, Transform3D.IDENTITY)
		made = MultiMeshInstance3D.new()
		(made as MultiMeshInstance3D).multimesh = group
	elif node is GPUParticles3D:
		var like := node as GPUParticles3D
		var spray := GPUParticles3D.new()
		spray.amount = 2
		spray.process_material = like.process_material
		spray.draw_pass_1 = like.draw_pass_1
		spray.transform_align = like.transform_align
		made = spray
	else:
		made = MeshInstance3D.new()
		(made as MeshInstance3D).mesh = _mesh_of(node)
		for i in (node as MeshInstance3D).get_surface_override_material_count():
			var look := (node as MeshInstance3D).get_surface_override_material(i)
			(made as MeshInstance3D).set_surface_override_material(i, look)
	made.material_override = node.material_override
	made.cast_shadow = node.cast_shadow
	made.layers = LAYER
	made.custom_aabb = AABB(Vector3.ONE * -20.0, Vector3.ONE * 40.0)  # never thought to be out of view
	return made
