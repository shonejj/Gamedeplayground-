class_name Throng
extends Node3D
## Draws many people at once. Close by they get the good model, further away a simple one.

const NEAR := 75.0
const FAR := 900.0
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var _groups: Array[MultiMesh] = []
var _eye := Vector3.ZERO
var _shown: PackedInt32Array = []  # which of the two models each person uses now, -1 for none
var _styles: PackedInt32Array = []


func setup(tints: Array[Color], random: RandomNumberGenerator) -> void:
	for level in 2:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.use_custom_data = true
		group.mesh = People.mesh(level)
		group.instance_count = tints.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = group
		node.material_override = People.material(true)
		node.custom_aabb = AABB(Vector3(-1100, 0, -1100), Vector3(2200, 1300, 2200))
		add_child(node)
		_groups.append(group)
		for i in tints.size():
			group.set_instance_color(i, tints[i].srgb_to_linear())
			group.set_instance_transform(i, HIDDEN)
	for i in tints.size():
		_shown.append(-1)
		_styles.append(random.randi() % 36)


func begin() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_eye = camera.global_position


## Show person i at a place, t (0 to 1) of the way through a movement.
func put(i: int, place: Transform3D, move: String, t: float) -> void:
	var away := place.origin.distance_squared_to(_eye)
	var level := 0 if away < NEAR * NEAR else (1 if away < FAR * FAR else -1)
	if _shown[i] != level:
		if _shown[i] >= 0:
			_groups[_shown[i]].set_instance_transform(i, HIDDEN)
		_shown[i] = level
	if level < 0:
		return
	_groups[level].set_instance_transform(i, place.scaled_local(Vector3.ONE * People.SIZE))
	_groups[level].set_instance_custom_data(i, People.moment(move, t, _styles[i]))
