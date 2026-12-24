class_name Throng
extends Node3D
## Draws many people at once. Close by they get the good model, further away a simple one.
##
## Each picture starts empty: call begin(), put() for everyone, then finish(). Only people the
## camera can see are handed to the graphics card, so a big crowd costs no more than what shows.

const NEAR := 75.0
const FAR := 900.0
const SHADOW := 14.0  # people this far outside the picture still throw a shadow into it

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
		node.custom_aabb = AABB(Vector3(-1100, 0, -1100), Vector3(2200, 1300, 2200))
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


## Show person i at a place, t (0 to 1) of the way through a movement.
func put(i: int, place: Transform3D, move: String, t: float) -> void:
	var away := place.origin.distance_squared_to(_eye)
	if away > FAR * FAR:
		return
	for edge in _edges:
		if edge.distance_to(place.origin) > SHADOW:
			return
	var level := 0 if away < NEAR * NEAR else 1
	var group := _groups[level]
	var spot := _used[level]
	_used[level] += 1
	if _wearing[level][spot] != i:
		_wearing[level][spot] = i
		group.set_instance_color(spot, _tints[i])
	group.set_instance_transform(spot, place.scaled_local(Vector3.ONE * People.SIZE))
	group.set_instance_custom_data(spot, People.moment(move, t, _styles[i]))


func finish() -> void:
	for level in 2:
		_groups[level].visible_instance_count = _used[level]


## How many people are being drawn: with the good model, and with the simple one.
func shown() -> Vector2i:
	return Vector2i(_used[0], _used[1])
