class_name Tumble
extends RefCounted
## A fall: the body goes limp and rolls through the snow until it comes to rest.
##
## The joints are points that remember where they were (Verlet integration), held together by sticks
## of fixed length. In world space.

enum { HIPS, CHEST, HEAD, SHOULDER_L, ELBOW_L, HAND_L, HIP_L, KNEE_L, FOOT_L }
const RIGHT := 6  # added to the left side's numbers
const COUNT := 15
const STEP := 1.0 / 120.0
const STICKS: Array[Vector2i] = [
	Vector2i(HIPS, CHEST),
	Vector2i(CHEST, HEAD),
	Vector2i(CHEST, SHOULDER_L),
	Vector2i(SHOULDER_L, ELBOW_L),
	Vector2i(ELBOW_L, HAND_L),
	Vector2i(HIPS, HIP_L),
	Vector2i(HIP_L, KNEE_L),
	Vector2i(KNEE_L, FOOT_L),
	Vector2i(CHEST, SHOULDER_L + RIGHT),
	Vector2i(SHOULDER_L + RIGHT, ELBOW_L + RIGHT),
	Vector2i(ELBOW_L + RIGHT, HAND_L + RIGHT),
	Vector2i(HIPS, HIP_L + RIGHT),
	Vector2i(HIP_L + RIGHT, KNEE_L + RIGHT),
	Vector2i(KNEE_L + RIGHT, FOOT_L + RIGHT),
	# The trunk is stiff.
	Vector2i(SHOULDER_L, SHOULDER_L + RIGHT),
	Vector2i(HIP_L, HIP_L + RIGHT),
	Vector2i(SHOULDER_L, HIP_L),
	Vector2i(SHOULDER_L + RIGHT, HIP_L + RIGHT),
	Vector2i(SHOULDER_L, HIP_L + RIGHT),
	Vector2i(SHOULDER_L + RIGHT, HIP_L),
	Vector2i(CHEST, HIP_L),
	Vector2i(CHEST, HIP_L + RIGHT),
	Vector2i(HEAD, SHOULDER_L),
	Vector2i(HEAD, SHOULDER_L + RIGHT),
]
## Pairs that never come closer than this share of their distance: joints do not fold flat.
const LIMITS: Array[Vector2i] = [
	Vector2i(SHOULDER_L, HAND_L),
	Vector2i(SHOULDER_L + RIGHT, HAND_L + RIGHT),
	Vector2i(HIP_L, FOOT_L),
	Vector2i(HIP_L + RIGHT, FOOT_L + RIGHT),
	Vector2i(KNEE_L, KNEE_L + RIGHT),
	Vector2i(FOOT_L, FOOT_L + RIGHT),
	Vector2i(CHEST, KNEE_L),
	Vector2i(CHEST, KNEE_L + RIGHT),
	Vector2i(HEAD, HAND_L),
	Vector2i(HEAD, HAND_L + RIGHT),
]

var points: PackedVector3Array = []

var _before: PackedVector3Array = []
var _lengths: PackedFloat32Array = []
var _least: PackedFloat32Array = []
var _size := 1.0
var _time := 0.0


## Start from where the body is now. push: how fast it goes, whirl: how fast it spins.
func start(figure: Figure, place: Transform3D, push: Vector3, whirl: Vector3) -> void:
	var b := figure.bones
	points = [
		b[Figure.HIPS].origin,
		b[Figure.NECK].origin,
		b[Figure.HEAD] * Vector3(0.0, 0.10, 0.0),
	]
	for s: int in [Figure.LEFT, Figure.RIGHT]:
		for part: int in [Figure.ARM, Figure.FOREARM, Figure.HAND, Figure.THIGH, Figure.SHIN]:
			points.append(b[s + part].origin)
		points.append(b[s + Figure.FOOT].origin)
	_size = place.basis.x.length()
	for i in COUNT:
		points[i] = place * points[i]
	_before = points.duplicate()
	var middle := points[HIPS]
	for i in COUNT:
		_before[i] -= (push + whirl.cross(points[i] - middle)) * STEP
	_lengths.clear()
	for stick in STICKS:
		_lengths.append(points[stick.x].distance_to(points[stick.y]))
	_least = [0.28, 0.28, 0.42, 0.42, 0.22, 0.24, 0.40, 0.40, 0.24, 0.24]
	_time = 0.0


## pull: the point the body should end up at, so it does not roll away from the player.
func step(delta: float, land: Land, gravity: float, pull: Vector3) -> void:
	_time += minf(delta, 0.05)
	while _time >= STEP:
		_time -= STEP
		var drift := (pull - points[HIPS]) * Vector3(1.0, 0.0, 1.0) * 0.035
		for i in COUNT:
			var at := points[i]
			var moved := (at - _before[i]) * 0.996
			_before[i] = at + drift
			points[i] = at + moved + drift + Vector3.DOWN * gravity * STEP * STEP
		for again in 5:
			for k in STICKS.size():
				_hold(STICKS[k], _lengths[k], false)
			for k in LIMITS.size():
				_hold(LIMITS[k], _least[k] * _size, true)
		for i in COUNT:
			var thick := (0.17 if i <= HEAD else 0.09) * _size
			var floor_y := land.floor_at(points[i] + Vector3.UP) + thick
			if points[i].y < floor_y:
				# Snow gives way a little and holds on to whatever digs in.
				var deep := floor_y - points[i].y
				points[i].y += deep * 0.7
				_before[i] = _before[i].lerp(points[i], clampf(0.05 + deep, 0.05, 0.35))


func _hold(pair: Vector2i, far: float, only_apart: bool) -> void:
	var line := points[pair.y] - points[pair.x]
	var now := maxf(line.length(), 0.0001)
	if only_apart and now > far:
		return
	line *= (now - far) / now * 0.5
	points[pair.x] += line
	points[pair.y] -= line


## Put the figure where the points are. place: the figure's space in the world.
func pose(figure: Figure, place: Transform3D) -> void:
	var back := place.affine_inverse()
	var p: Array[Vector3] = []
	for at in points:
		p.append(back * at)
	var across := (p[HIP_L + RIGHT] - p[HIP_L]).normalized()
	var trunk := _upright(across, p[CHEST] - p[HIPS])
	var middle := (p[HIP_L] + p[HIP_L + RIGHT]) * 0.5
	var to_hips := (
		Figure.rest[Figure.HIPS]
		- (Figure.rest[Figure.LEFT + Figure.THIGH] + Figure.rest[Figure.RIGHT + Figure.THIGH]) * 0.5
	)
	figure.hips = Transform3D(trunk, middle + trunk * to_hips)
	var chest := _upright((p[SHOULDER_L + RIGHT] - p[SHOULDER_L]).normalized(), p[CHEST] - p[HIPS])
	var turn := (trunk.transposed() * chest).get_euler()
	figure.bend = Vector3(-turn.x, turn.y, turn.z).limit_length(0.9)
	figure.look = chest * _upright(Vector3.RIGHT, chest.transposed() * (p[HEAD] - p[CHEST]))
	for i in 2:
		var s := i * RIGHT
		figure.hands[i] = p[HAND_L + s]
		figure.elbows[i] = p[ELBOW_L + s] - (p[SHOULDER_L + s] + p[HAND_L + s]) * 0.5
		figure.knees[i] = p[KNEE_L + s] - (p[HIP_L + s] + p[FOOT_L + s]) * 0.5 - trunk.z * 0.05
		figure.poles[i] = p[HAND_L + s] - p[ELBOW_L + s] + Vector3.DOWN * 0.1
		var shin := (p[KNEE_L + s] - p[FOOT_L + s]).normalized()
		var foot := _upright(trunk.x, shin)
		var bone := Figure.LEFT + i * 9
		var sole := Figure.rest[bone + Figure.FOOT] - Figure.rest[bone + Figure.SKI]
		figure.feet[i] = Transform3D(foot, p[FOOT_L + s] - foot * sole)


static func _upright(right: Vector3, up: Vector3) -> Basis:
	var y := up.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
