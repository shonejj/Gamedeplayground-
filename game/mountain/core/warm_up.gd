class_name WarmUp
extends Node3D
## Draws one small copy of everything in front of the camera, behind the loading picture.
##
## The graphics driver translates each kind of surface when it is first drawn, which takes a while.
## A browser cannot prepare that earlier, so a run would stumble when something new comes into view.
## There only what the title shows is waited for. The rest gets ready while the title is up.

const AWAY := 6.0
const COLUMNS := 14
const AT_ONCE := 6  # so many new things in each picture, so the loading bar keeps moving
const PATIENCE := 6000  # milliseconds without any progress, see all_ready()
const LAYER := 1 << 18  # the camera sees nothing else meanwhile

static var _most := 1
static var _spare: WarmUp  # kept in a browser, see prepare()
static var _prepared: Array[bool] = []  # with shadows, without shadows

var _camera: Camera3D
var _sees := 0
var _shown := 0
var _needed := 0  # so many of them are in the first view; they come first


## Call it with the finished game, show_more() before each picture until all is out, then finish().
static func of(game: Node, camera: Camera3D) -> WarmUp:
	var all := WarmUp.new()
	var seen := {}
	var is_web := OS.has_feature("web")
	var walls := camera.get_frustum() if is_web else ([] as Array[Plane])
	for node: GeometryInstance3D in game.find_children("*", "GeometryInstance3D", true, false):
		var key := _kind(node)
		if key == "":
			continue
		var is_needed := not is_web or _is_in_view(node, camera.global_position, walls)
		if key not in seen:
			seen[key] = _sample(node)
			all.add_child(seen[key])
		elif not is_needed or (seen[key] as Node).get_index() < all._needed:
			continue
		if is_needed:
			all.move_child(seen[key], 0)
			all._needed += 1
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


## Brings out the next few things to draw. A browser gets all at once, because it prepares many side
## by side (tools/engine). Returns which part of the work is behind it, up to 1.
func show_more() -> float:
	for i in _needed if OS.has_feature("web") else AT_ONCE:
		if _shown < _needed:
			(get_child(_shown) as Node3D).visible = true
			_shown += 1
	return float(_shown) / maxi(_needed, 1)


## How much of what was brought out is ready, up to 1. Our browser engine prepares everything at the
## same time in the background (tools/engine); elsewhere it is ready once it has been drawn.
static func ready_part() -> float:
	if not OS.has_feature("web"):
		return 1.0
	var waiting := RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW
	)
	_most = maxi(_most, waiting)
	return 1.0 - float(waiting) / _most


func finish() -> void:
	_camera.cull_mask = _sees
	if OS.has_feature("web"):
		_camera.remove_child(self)
		_spare = self
		for sample: Node3D in get_children():
			sample.visible = true
	else:
		queue_free()


## In a browser, what the title did not show is not ready yet, and surfaces with and without shadows
## are different programs. This prepares one kind beside the game, in a tiny hidden picture.
static func prepare(near: Node, has_shadows: bool, environment: Environment) -> void:
	while _spare and _spare.get_parent():
		await RenderingServer.frame_post_draw  # one kind after the other
	if _spare == null or has_shadows in _prepared:
		return
	_prepared.append(has_shadows)
	var picture := SubViewport.new()
	picture.size = Vector2i(16, 16)
	picture.own_world_3d = true
	picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye := Camera3D.new()
	eye.environment = environment
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = has_shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.layers |= LAYER
	eye.add_child(_spare)
	picture.add_child(eye)
	picture.add_child(sun)
	near.add_child(picture)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await all_ready()
	eye.remove_child(_spare)
	picture.queue_free()


## Waits for what was drawn last. Things only get ready while they are being drawn, so this comes
## before every change. When nothing moves for a while, the game goes on: they appear a bit later.
static func all_ready() -> void:
	var part := ready_part()
	var since := Time.get_ticks_msec()
	while part < 1.0 and Time.get_ticks_msec() - since < PATIENCE:
		await RenderingServer.frame_post_draw
		if ready_part() != part:
			since = Time.get_ticks_msec()
		part = ready_part()
		Loading.tell(part)


## Is some of it before the camera, and neither too close nor too far to be drawn?
static func _is_in_view(node: GeometryInstance3D, from: Vector3, walls: Array[Plane]) -> bool:
	if not node.is_visible_in_tree():
		return false
	var box := node.global_transform * node.get_aabb()
	var away := box.get_center().distance_to(from)
	var wide := box.size.length() * 0.5
	if node.visibility_range_end > 0.0 and away - wide > node.visibility_range_end:
		return false
	for wall in walls:
		if wall.distance_to(box.get_support(-wall.normal)) > 0.0:
			return false
	return true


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
