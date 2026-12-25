class_name Gates
extends Node3D
## Poles on springs. Ski into one and it slaps down, then whips back up.

const FOOT := 0.12  # the joint, just above the snow

var model := "slalom"
var middle := 0.55  # from its origin
var reach := 0.85
var far := 0.0  # from how far they can be seen, 0 for any distance
var rider: Rider
var spots: Array[Transform3D] = []
var colours: Array[Color] = []

var _shown: MultiMesh
var _bend: Array[Spring] = []
var _awake: Array[int] = []
var _rests := PackedFloat32Array()
var _around := AABB()


func _ready() -> void:
	if spots.is_empty():
		return
	var node := Kit.many(self, model, spots, "things", colours)
	node.visibility_range_end = far
	_shown = node.multimesh
	_around = AABB(spots[0].origin, Vector3.ZERO)
	for spot in spots:
		_around = _around.expand(spot.origin)
		_bend.append(Spring.new(9.0, 0.15))
	_rests.resize(spots.size())
	_around = _around.grow(8.0)


func _physics_process(delta: float) -> void:
	if _awake.is_empty() and not _around.has_point(rider.position):
		return
	var fast := rider.speed()
	for i in spots.size():
		_rests[i] -= delta
		if _rests[i] > 0.0 or fast < 1.5:
			continue
		var off := rider.position - spots[i] * Vector3(middle, 0.0, 0.0)
		if absf(off.y) < 2.2 and off.x * off.x + off.z * off.z < reach * reach:
			_rests[i] = 0.5
			_knock(i, rider.velocity)


## Between the movement steps too, so they swing evenly on fast screens.
func _process(delta: float) -> void:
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
