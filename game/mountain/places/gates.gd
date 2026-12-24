class_name Gates
extends Node3D
## Slalom poles on springs. Ski into one and it slaps down, then whips back up.

const FOOT := 0.12  # the joint, just above the snow
const REACH := 0.85

var rider: Rider
var spots: Array[Transform3D] = []
var colours: Array[Color] = []

var _shown: MultiMesh
var _bend: Array[Spring] = []
var _awake: Array[int] = []
var _rests := PackedFloat32Array()


func _ready() -> void:
	_shown = Kit.many(self, "slalom", spots, "things", colours).multimesh
	for spot in spots:
		_bend.append(Spring.new(9.0, 0.15))
	_rests.resize(spots.size())


func _physics_process(delta: float) -> void:
	var fast := rider.speed()
	for i in spots.size():
		_rests[i] -= delta
		if _rests[i] > 0.0 or fast < 1.5:
			continue
		var middle := spots[i].translated_local(Vector3(0.55, 0.0, 0.0)).origin
		var off := rider.position - middle
		if absf(off.y) < 2.2 and off.x * off.x + off.z * off.z < REACH * REACH:
			_rests[i] = 0.5
			_knock(i, rider.velocity)
	for i: int in _awake.duplicate():
		var spring := _bend[i]
		spring.step(delta)
		# The snow stops it.
		var lean := Vector2(spring.at.x, spring.at.z)
		if lean.length() > 1.45:
			lean = lean.normalized() * 1.45
			spring.at = Vector3(lean.x, 0.0, lean.y)
			spring.speed *= -0.25
		if lean.length() < 0.004 and spring.speed.length() < 0.02:
			spring.rest()
			_awake.erase(i)
		_place(i)


func _knock(i: int, push: Vector3) -> void:
	var flat := Vector3(push.x, 0.0, push.z).limit_length(22.0)
	_bend[i].speed += flat * 1.6
	if i not in _awake:
		_awake.append(i)
	Soundscape.hit("gate", spots[i].origin, clampf(flat.length() / 20.0, 0.25, 0.8))


func _place(i: int) -> void:
	var lean := Vector3(_bend[i].at.x, 0.0, _bend[i].at.z)
	var turn := Basis.IDENTITY
	if lean.length() > 0.001:
		turn = Basis(Vector3.UP.cross(lean).normalized(), lean.length())
	var joint := spots[i].origin + Vector3.UP * FOOT
	var place := Transform3D(turn, joint) * Transform3D(Basis.IDENTITY, -joint) * spots[i]
	_shown.set_instance_transform(i, place)
