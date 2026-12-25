class_name Forest
extends Node3D
## Every fir on the mountain. Trees close by are built from branches, the others are pictures.
## Each tree switches by its own distance, so nothing pops up in squares.

const WORLD := "res://mountain/world/"
const TILE := 512.0  # far trees are drawn in squares this big
const KINDS := 3
const MOVED := 6.0  # metres the camera may move before the near trees are gathered again
const SPARE := 8.0  # and so far it may go on until that is done
const ROOM := 64  # places for trees are added in steps of this many

@export var land: Land

var near_range := 105.0
## Within this distance trees have all their branches, beyond it half of them.
var full_range := 48.0

var _near: Array[MultiMesh] = []
var _looks: Array[ShaderMaterial] = []
var _far_look: ShaderMaterial
var _gathered := Vector3.INF
var _to_do := 0  # groups of near trees that still have to be gathered, one in each picture
var _shaken := Vector4.ZERO  # the tree (x, z) and which way its top was pushed (x, z)
var _shake_time := INF


func _ready() -> void:
	_add_near()
	_add_far()


func _add_near() -> void:
	var scene := (load(WORLD + "trees.glb") as PackedScene).instantiate()
	for level in 2:
		var look := _material("tree")
		look.set_shader_parameter("branch_tex", load(WORLD + "branches.png"))
		look.set_shader_parameter("facing_tex", load(WORLD + "branches_n.png"))
		_looks.append(look)
		for kind in KINDS:
			var node := scene.find_child("fir_%d_%d" % [kind, level]) as MeshInstance3D
			var group := MultiMesh.new()
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.use_colors = true
			group.mesh = node.mesh
			group.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
			_near.append(group)
			var shown := MultiMeshInstance3D.new()
			shown.multimesh = group
			shown.material_override = look
			shown.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
			add_child(shown)
	scene.free()
	set_ranges(near_range, full_range)


func _add_far() -> void:
	_far_look = _material("tree_far")
	_far_look.set_shader_parameter("tree_tex", load(WORLD + "firs.png"))
	_far_look.set_shader_parameter("facing_tex", load(WORLD + "firs_n.png"))
	_far_look.set_shader_parameter("far_tex", load(WORLD + "far.png"))
	_far_look.set_shader_parameter("near_range", near_range)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	# After the table: for each tile its place, its first tree, how many there are, and the lowest and
	# highest ground.
	var table := land.tree_table
	for i in range(Land.TREE_SIDE * Land.TREE_SIDE * 4, table.size(), 6):
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.mesh = card
		group.instance_count = table[i + 3]
		group.buffer = land.trees.slice(
			table[i + 2] * Land.TREE, (table[i + 2] + table[i + 3]) * Land.TREE
		)
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = group
		shown.material_override = _far_look
		shown.custom_aabb = AABB(
			Vector3(table[i] * TILE - 6.0, table[i + 4] - 2.0, table[i + 1] * TILE - 6.0),
			Vector3(TILE + 12.0, table[i + 5] - table[i + 4] + 16.0, TILE + 12.0)
		)
		add_child(shown)


func _material(shader: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://mountain/land/%s.gdshader" % shader)
	made.set_shader_parameter("surface_tex", load(WORLD + "surface.png"))
	return made


## How far away trees keep their branches.
func set_ranges(near: float, full: float) -> void:
	near_range = near
	full_range = full
	_looks[0].set_shader_parameter("range", Vector2(0.0, full))
	_looks[1].set_shader_parameter("range", Vector2(full, near))
	if _far_look:
		_far_look.set_shader_parameter("near_range", near)
	_gathered = Vector3.INF


## Without shadows in the game, trees need a dark side of their own.
func set_own_shade(is_on: bool) -> void:
	for look in _looks:
		look.set_shader_parameter("own_shade", float(is_on))


func set_focus(at: Vector3) -> void:
	for look in _looks:
		look.set_shader_parameter("focus", at)


## 0 in the open, 1 in thick forest.
func density_at(at: Vector3) -> float:
	var count := 0
	for z in range(-1, 2):
		for x in range(-1, 2):
			var square := Land.tree_square(at.x + x * Land.TREE_CELL, at.z + z * Land.TREE_CELL)
			if square >= 0:
				count += land.tree_table[square + 3] - land.tree_table[square]
	return clampf(count / 22.0, 0.0, 1.0)


## Somebody ran into the tree next to this place, going this way.
func shake(at: Vector3, way: Vector3) -> void:
	var tree := land.touching(at, 1.6)
	_shaken = Vector4(tree.x, tree.y, way.x, way.z)
	_shake_time = 0.0


func _process(delta: float) -> void:
	_shake_time += delta
	if _shake_time < 1.6:
		var out := sin(_shake_time * 22.0) * exp(-_shake_time * 3.2) * 0.6
		var now := Vector4(_shaken.x, _shaken.y, _shaken.z * out, _shaken.w * out)
		_looks[0].set_shader_parameter("shaken", now)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position
	if at.distance_to(_gathered) > 60.0:
		_gathered = at
		for i in _near.size():
			_gather(i)
		_to_do = 0
	elif _to_do > 0:
		_to_do -= 1
		_gather(_to_do)
	elif at.distance_to(_gathered) > MOVED:
		_gathered = at
		_to_do = _near.size()


## Fills one group with the trees around. All groups at once would hold up the picture.
func _gather(i: int) -> void:
	var kind := i % KINDS
	var reach := (full_range if i < KINDS else near_range) + MOVED + SPARE
	var trees := PackedFloat32Array()
	var steps := ceili(reach / Land.TREE_CELL)
	var here := Vector2(_gathered.x, _gathered.z)
	var middle := (here / Land.TREE_CELL).floor() + Vector2.ONE * 0.5
	var table := land.tree_table
	for z in range(-steps, steps + 1):
		for x in range(-steps, steps + 1):
			var at := (middle + Vector2(x, z)) * Land.TREE_CELL
			if at.distance_to(here) - Land.TREE_CELL * 0.71 > reach:
				continue
			var square := Land.tree_square(at.x, at.y)
			if square >= 0 and table[square + kind + 1] > table[square + kind]:
				trees.append_array(
					land.trees.slice(
						table[square + kind] * Land.TREE, table[square + kind + 1] * Land.TREE
					)
				)
	var group := _near[i]
	var count := trees.size() / Land.TREE
	# Asking for new places is slow, so there are always some to spare.
	if count > group.instance_count:
		group.instance_count = ceili(count * 1.25 / ROOM) * ROOM
	if group.instance_count > 0:
		trees.resize(group.instance_count * Land.TREE)
		group.buffer = trees
	group.visible_instance_count = count
