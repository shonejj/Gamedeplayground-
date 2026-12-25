class_name Puck
extends Node3D
## Slides over the ice when the player runs into it, and counts when it goes into a goal.

const SIZE := 0.31
const RUB := 0.55  # metres per second it loses every second
const BOUNCE := 0.72
const REACH := 1.05  # how close skates have to come
const FASTEST := 24.0
const REST := 1.5  # seconds in the net before it comes back
const HELP := 0.45  # how much a shot bends towards a goal it nearly points at

var rider: Rider
var field: Oval
var goals: Array[Transform3D] = []
var goal_size: Vector2  # half its width, and its depth
var velocity := Vector3.ZERO
var scored := 0

var _shape: MeshInstance3D
var _now := Vector3.ZERO
var _before := Vector3.ZERO
var _resting := 0.0
var _wait := 0.0  # seconds before it can be hit again


func _ready() -> void:
	_shape = Kit.put(self, "puck")
	_shape.visibility_range_end = 300.0
	put_back()


func put_back() -> void:
	velocity = Vector3.ZERO
	_now = field.middle + Vector3.UP * 3.0
	_before = _now
	_resting = 0.0


func spot() -> Vector3:
	return _now


func _process(_delta: float) -> void:
	_shape.position = _before.lerp(_now, Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	_before = _now
	if _now.distance_squared_to(rider.position) > 150.0 * 150.0:
		return
	_wait -= delta
	if _resting > 0.0:
		_resting -= delta
		if _resting <= 0.0:
			put_back()
			return
	_meet_rider()
	var ice := field.middle.y
	if _now.y > ice:
		velocity.y -= 16.0 * delta
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(Vector3.ZERO, RUB * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	var from := _now
	_now += velocity * delta
	if _now.y < ice:
		_now.y = ice
		if velocity.y < -2.0:
			_sound(-velocity.y * 0.5)
		velocity.y = maxf(-velocity.y * 0.35, 0.0) if velocity.y < -1.5 else 0.0
	if _resting <= 0.0:
		_meet_goals(from)
	_meet_edge()


func _meet_rider() -> void:
	var out := (_now - rider.position) * Vector3(1.0, 0.0, 1.0)
	var is_near := out.length() < REACH and absf(_now.y - rider.position.y) < 0.8
	if not is_near or _resting > 0.0 or not rider.on_snow() or _wait > 0.0:
		return
	var ahead := rider.velocity * Vector3(1.0, 0.0, 1.0)
	var way := out.normalized() if out.length() > 0.05 else rider.forward()
	if ahead.length() > 1.0:
		way = (way * 0.45 + ahead.normalized()).normalized()
	way = _aim(way)
	var hard := ahead.dot(way) - velocity.dot(way)
	if hard < 0.3:
		return
	velocity += way * (hard * 1.45 + 1.2)
	velocity = velocity.limit_length(FASTEST)
	_wait = 0.12
	_sound(hard)


## A shot that nearly points at a goal gets a little help.
func _aim(way: Vector3) -> Vector3:
	for goal in goals:
		var to := (goal.origin - _now) * Vector3(1.0, 0.0, 1.0)
		var is_in_front := goal.basis.z.dot(to) > 1.0
		if is_in_front and way.angle_to(to) < 0.5:
			return way.slerp(to.normalized(), HELP)
	return way


func _meet_edge() -> void:
	var away := field.outside(_now) + SIZE + 0.35
	if away <= 0.0:
		return
	var out := field.out(_now)
	_now -= out * away
	var into := velocity.dot(out)
	if into > 0.0:
		velocity -= out * into * (1.0 + BOUNCE)
		if into > 0.8:
			_sound(into)


## In at the front counts. The posts and the back of the net throw it off.
func _meet_goals(from: Vector3) -> void:
	for goal in goals:
		var was := goal.affine_inverse() * from
		var at := goal.affine_inverse() * _now
		var is_wide := absf(at.x) > goal_size.x + SIZE
		if is_wide or at.z < -SIZE or at.z > goal_size.y + SIZE:
			continue
		if was.z <= 0.0 and absf(at.x) < goal_size.x - SIZE * 0.5:
			if at.z > 0.0:
				_score(goal)
			return
		# From outside: back to where it came from.
		var normal := goal.basis.z * (-1.0 if was.z <= 0.0 else 1.0)
		if was.z > 0.0 and was.z < goal_size.y:
			normal = goal.basis.x * signf(was.x)
		var into := velocity.dot(normal)
		if into < 0.0:
			velocity -= normal * into * (1.0 + BOUNCE)
			_sound(-into)
		_now = from + normal * 0.02
		return


func _score(goal: Transform3D) -> void:
	scored += 1
	_resting = REST
	velocity = goal.basis.z * 0.9
	_sound(9.0)
	rider.combo.add("Goal", 260)
	Sfx.play("flag")


func _sound(hard: float) -> void:
	Soundscape.hit("puck", _now, clampf(hard * 0.09, 0.08, 0.9))
