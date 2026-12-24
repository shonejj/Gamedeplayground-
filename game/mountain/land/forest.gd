class_name Forest
extends Node3D
## Every fir on the mountain. Trees close by are built from branches, the others are pictures.
## Each tree switches by its own distance, so nothing pops up in squares.

const WORLD := "res://mountain/world/"
const TILE := 256.0  # far trees are drawn in squares this big
const CELL := 16.0  # near trees are looked up in squares this big
const KINDS := 3
const NEAR_ROW := 20  # numbers per near tree: place, colour, how it is shaken
const MOVED := 6.0  # metres the camera may move before the near trees are gathered again

@export var land: Land

var near_range := 105.0
## Within this distance trees have all their branches, beyond it half of them.
var full_range := 48.0

var _cells := {}  # Vector2i: for each kind, a ready-made piece of MultiMesh buffer
var _near: Array[MultiMesh] = []
var _looks: Array[ShaderMaterial] = []
var _far_look: ShaderMaterial
var _gathered := Vector3.INF


func _ready() -> void:
	var rows := Land.read_rows("trees.bin")
	var tiles := {}
	for i in range(0, rows.size(), 6):
		var at := Vector3(rows[i], rows[i + 1], rows[i + 2])
		var size := rows[i + 3]
		var kind := int(rows[i + 5])
		var turn := Basis(Vector3.UP, rows[i + 4]).scaled(Vector3.ONE * size)
		land.add_solid(at, 0.42 * size, at.y + 7.0 * size)
		var piece := PackedFloat32Array(
			[
				turn.x.x,
				turn.y.x,
				turn.z.x,
				at.x,
				turn.x.y,
				turn.y.y,
				turn.z.y,
				at.y,
				turn.x.z,
				turn.y.z,
				turn.z.z,
				at.z,
				0.0,
				0.0,
				0.0,
				0.0
			]
		)
		var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if cell not in _cells:
			_cells[cell] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		_cells[cell][kind].append_array(piece.slice(0, 12))
		_cells[cell][kind].append_array(PackedFloat32Array([1, 1, 1, 1, 0, 0, 0, 0]))
		var tile := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
		if tile not in tiles:
			tiles[tile] = PackedFloat32Array()
		# The small kind has no photographs of its own; the second one stands in for it.
		if kind == 2:
			var small := 6.0 / 7.4
			for k: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
				piece[k] *= small
		piece[12] = float(mini(kind, 1))
		piece[13] = fposmod(at.x * 0.37 + at.z * 0.71, 1.0)
		tiles[tile].append_array(piece)
	_add_near()
	_add_far(tiles)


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
			# White, as the web version would otherwise draw every branch black.
			group.use_colors = true
			group.use_custom_data = true
			group.mesh = node.mesh
			_near.append(group)
			var shown := MultiMeshInstance3D.new()
			shown.multimesh = group
			shown.material_override = look
			shown.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
			add_child(shown)
	scene.free()
	set_ranges(near_range, full_range)


func _add_far(tiles: Dictionary) -> void:
	_far_look = _material("tree_far")
	_far_look.set_shader_parameter("tree_tex", load(WORLD + "firs.png"))
	_far_look.set_shader_parameter("facing_tex", load(WORLD + "firs_n.png"))
	_far_look.set_shader_parameter("near_range", near_range)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	for tile: Vector2i in tiles:
		var piece: PackedFloat32Array = tiles[tile]
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_custom_data = true
		group.mesh = card
		group.instance_count = piece.size() / 16
		group.buffer = piece
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = group
		shown.material_override = _far_look
		var low := INF
		var high := -INF
		for i in range(7, piece.size(), 16):
			low = minf(low, piece[i])
			high = maxf(high, piece[i])
		shown.custom_aabb = AABB(
			Vector3(tile.x * TILE - 6.0, low - 2.0, tile.y * TILE - 6.0),
			Vector3(TILE + 12.0, high - low + 16.0, TILE + 12.0)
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


func set_focus(at: Vector3) -> void:
	for look in _looks:
		look.set_shader_parameter("focus", at)


## 0 in the open, 1 in thick forest.
func density_at(at: Vector3) -> float:
	var count := 0
	var middle := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for z in range(-1, 2):
		for x in range(-1, 2):
			for kind: PackedFloat32Array in _cells.get(middle + Vector2i(x, z), []):
				count += kind.size() / NEAR_ROW
	return clampf(count / 22.0, 0.0, 1.0)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if camera.global_position.distance_to(_gathered) > MOVED:
		_gather(camera.global_position)


func _gather(from: Vector3) -> void:
	_gathered = from
	for level in 2:
		var reach := (full_range if level == 0 else near_range) + MOVED + 2.0
		var pieces: Array[PackedFloat32Array] = [
			PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()
		]
		var steps := ceili(reach / CELL)
		var middle := Vector2i(floori(from.x / CELL), floori(from.z / CELL))
		for z in range(-steps, steps + 1):
			for x in range(-steps, steps + 1):
				var cell := middle + Vector2i(x, z)
				if cell not in _cells:
					continue
				var away := (
					Vector2((cell.x + 0.5) * CELL - from.x, (cell.y + 0.5) * CELL - from.z).length()
				)
				if away - CELL * 0.71 > reach:
					continue
				for kind in KINDS:
					pieces[kind].append_array(_cells[cell][kind])
		for kind in KINDS:
			var group := _near[level * KINDS + kind]
			group.instance_count = pieces[kind].size() / NEAR_ROW
			if group.instance_count > 0:
				group.buffer = pieces[kind]
