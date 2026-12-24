class_name Rings
extends Node3D
## Rings of drifting snow in the sky. Fly through one for a push.

@export var rider: Rider

var _group: MultiMesh
var _spots: Array[Transform3D] = []
var _pulse: Array[float] = []


func _ready() -> void:
	var ring := QuadMesh.new()
	ring.size = Vector2.ONE * 14.5
	ring.orientation = PlaneMesh.FACE_Y
	for line: Array in Land.places.rings:
		for spot: Array in line:
			var turn := Basis(Vector3.UP, deg_to_rad(spot[3])) * Basis(Vector3.RIGHT, PI / 2.0)
			_spots.append(Transform3D(turn, Land.vec(spot)))
			_pulse.append(0.0)
	_group = MultiMesh.new()
	_group.transform_format = MultiMesh.TRANSFORM_3D
	_group.use_colors = true
	_group.mesh = ring
	_group.instance_count = _spots.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = _group
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = Weather.SOFT
	look.set_shader_parameter("kind", 1)
	look.set_shader_parameter("puff", load("res://mountain/world/cloud.png"))
	node.material_override = look
	add_child(node)


func _process(delta: float) -> void:
	var at := rider.visible_position + Vector3.UP * 1.5
	for i in _spots.size():
		var spot := _spots[i]
		if spot.origin.distance_squared_to(at) < 60.0:
			_pulse[i] = 1.0
		_pulse[i] = move_toward(_pulse[i], 0.0, delta * 0.8)
		var size := 1.0 + _pulse[i] * 0.45
		_group.set_instance_transform(i, spot.scaled_local(Vector3.ONE * size))
		var away := spot.origin.distance_to(at)
		var seen := 1.0 - smoothstep(330.0, 620.0, away)
		_group.set_instance_color(i, Color(1, 1, 1, seen * (0.55 + 0.45 * _pulse[i])))
