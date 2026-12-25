class_name Throng
extends Node3D
## Draws many people at once. Close by they get the good model, further away a simple one.
##
## Each picture starts empty: call begin(), put() for everyone, then finish(). Only people the
## camera can see are handed to the graphics card, so a big crowd costs no more than what shows.

const WORLD := AABB(
	Vector3(-Land.HALF, 0.0, -Land.HALF), Vector3(2.0 * Land.HALF, 2400.0, 2.0 * Land.HALF)
)
const FAR := 900.0
const SHADOW := 14.0  # people this far outside the picture still throw a shadow into it

static var near := 70.0  # the good model up to here

var _groups: Array[MultiMesh] = []
var _tints: Array[Color] = []
var _styles: PackedInt32Array = []
var _used: PackedInt32Array = [0, 0]  # people shown so far with each of the two models
var _wearing: Array[PackedInt32Array] = []  # whose colour each place in a group has, -1 for none
var _eye := Vector3.ZERO
var _edges: Array[Plane] = []  # of the picture, facing outwards


func setup(tints: Array[Color], random: RandomNumberGenerator) -> void:
	for i in tints.size():
		_tints.append(tints[i].srgb_to_linear())
		_styles.append(random.randi() % 36)
	for level in 2:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.use_custom_data = true
		group.mesh = People.mesh(level)
		group.instance_count = tints.size()
		group.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = group
		node.material_override = People.material(true)
		node.custom_aabb = WORLD
		add_child(node)
		_groups.append(group)
		var nobody := PackedInt32Array()
		nobody.resize(tints.size())
		nobody.fill(-1)
		_wearing.append(nobody)


func begin() -> void:
	_used[0] = 0
	_used[1] = 0
	var camera := get_viewport().get_camera_3d()
	if camera:
		_eye = camera.global_position
		_edges = camera.get_frustum()


## Which model shows somebody at this place: 0 the good one, 1 the simple one, -1 none at all.
func level_of(at: Vector3) -> int:
	var away := at.distance_squared_to(_eye)
	if away > FAR * FAR:
		return -1
	for edge in _edges:
		if edge.distance_to(at) > SHADOW:
			return -1
	return 0 if away < near * near else 1


func is_near(at: Vector3, reach: float) -> bool:
	return at.distance_squared_to(_eye) < reach * reach


## The number that decides about somebody's trousers and other colours.
func style(i: int) -> int:
	return _styles[i]


## Show person i at a place. moment: which pose, see People.
func put(i: int, place: Transform3D, moment: Color) -> void:
	var level := level_of(place.origin)
	if level < 0:
		return
	var group := _groups[level]
	var spot := _used[level]
	_used[level] += 1
	if _wearing[level][spot] != i:
		_wearing[level][spot] = i
		group.set_instance_color(spot, _tints[i])
	group.set_instance_transform(spot, place.scaled_local(Vector3.ONE * People.SIZE))
	group.set_instance_custom_data(spot, moment)


func finish() -> void:
	for level in 2:
		_groups[level].visible_instance_count = _used[level]


## How many people are being drawn: with the good model, and with the simple one.
func shown() -> Vector2i:
	return Vector2i(_used[0], _used[1])
