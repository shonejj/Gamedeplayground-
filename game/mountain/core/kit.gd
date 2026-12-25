class_name Kit
## The models from kit.glb and rocks.glb and the materials they share.

const WORLD := "res://mountain/world/"

const NEAR_BY := 130.0  # things so close together are drawn at once

## Tests without a screen cannot ask the graphics card where things are, so it is noted down.
static var is_noting := false

static var _meshes := {}
static var _materials := {}


static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		for file: String in ["kit.glb", "rocks.glb"]:
			var scene := (load(WORLD + file) as PackedScene).instantiate()
			for node in scene.find_children("*", "MeshInstance3D", true, false):
				_meshes[String(node.name)] = (node as MeshInstance3D).mesh
			scene.free()
	return _meshes[id]


## kind: "things" on the ground, "sky" for things in the air, "wing", "boulder", "glass".
static func material(kind: String) -> ShaderMaterial:
	if kind in _materials:
		return _materials[kind]
	var made := ShaderMaterial.new()
	made.set_shader_parameter("surface_tex", load(WORLD + "surface.png"))
	_materials[kind] = made
	if kind == "glass":
		made.shader = load("res://mountain/core/glass.gdshader")
		return made
	if kind == "boulder":
		made.shader = load("res://mountain/land/boulder.gdshader")
		made.set_shader_parameter("rock_tex", load(WORLD + "rock.png"))
		made.set_shader_parameter("cliffs_tex", load(WORLD + "cliffs.png"))
		return made
	made.shader = load("res://mountain/core/%s.gdshader" % ("wing" if kind == "wing" else "built"))
	made.set_shader_parameter("stuff_tex", load(WORLD + "materials.png"))
	made.set_shader_parameter("shape_tex", load(WORLD + "materials_n.png"))
	made.set_shader_parameter("snow_tex", load(WORLD + "snow.png"))
	made.set_shader_parameter("see_through", kind == "things")
	made.set_shader_parameter("on_ground", kind == "things")
	made.set_shader_parameter("glow", 0.9 if kind == "things" else 0.0)
	return made


static func set_focus(at: Vector3) -> void:
	material("things").set_shader_parameter("focus", at)


static func put(parent: Node3D, id: String, kind := "things") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(id)
	node.material_override = material(kind)
	parent.add_child(node)
	return node


## Many copies drawn at once. tints: optional colour per copy.
static func many(
	parent: Node3D,
	id: String,
	spots: Array[Transform3D],
	kind := "things",
	tints: Array[Color] = []
) -> MultiMeshInstance3D:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.use_custom_data = not tints.is_empty()
	group.mesh = mesh(id)
	group.instance_count = spots.size()
	for i in spots.size():
		group.set_instance_transform(i, spots[i])
		group.set_instance_color(i, Color.WHITE)
		if group.use_custom_data:
			group.set_instance_custom_data(i, tints[i % tints.size()].srgb_to_linear())
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	node.material_override = material(kind)
	if is_noting:
		node.set_meta(&"spots", spots)
	parent.add_child(node)
	return node


## Copies all over the world, drawn place by place and only up to a distance. The engine measures it
## to the middle of what is drawn at once, so one group for the whole world would never do.
static func scatter(
	parent: Node3D, id: String, spots: Array[Transform3D], far: float, tints: Array[Color] = []
) -> void:
	for place in places(spots):
		var here: Array[Transform3D] = []
		var colours: Array[Color] = []
		for i in place:
			here.append(spots[i])
			if tints:
				colours.append(tints[i % tints.size()])
		many(parent, id, here, "things", colours).visibility_range_end = far


## Which spots lie close together: lists of their numbers.
static func places(spots: Array[Transform3D]) -> Array[PackedInt32Array]:
	var middles := PackedVector3Array()
	var found: Array[PackedInt32Array] = []
	for i in spots.size():
		var at := spots[i].origin
		var k := 0
		while k < middles.size() and middles[k].distance_to(at) > NEAR_BY:
			k += 1
		if k == middles.size():
			middles.append(at)
			found.append(PackedInt32Array())
		found[k].append(i)
	return found
