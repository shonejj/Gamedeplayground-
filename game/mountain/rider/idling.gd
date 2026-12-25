class_name Idling
extends RefCounted
## Little things people do while they wait: look around, stretch, brush the snow off, warm their
## hands. One after the other with pauses, never the same twice in a row, and over at once when
## the player moves.

## Each with the seconds it takes.
const HABITS := {
	"look_out": 4.2,
	"stretch": 3.6,
	"brush": 3.8,
	"warm": 4.0,
	"goggles": 2.6,
	"stamp": 2.2,
	"lean": 6.5,
}
const PAUSE := Vector2(2.6, 6.0)

var habit := ""

var _names: Array[String] = []
var _t := 0.0
var _wait := 3.0
var _much := 0.0  # how far into the pose the body is
var _last := ""
var _quits := false
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # the hands, seen from the shoulders
var _quick := 0.0
var _random := RandomNumberGenerator.new()


func _init() -> void:
	_names.assign(HABITS.keys())


## Time goes on. Returns which boot should be stamped now: 0 for none, 1 left, 2 right.
func step(delta: float, stands: bool) -> int:
	if habit == "":
		_wait = _wait - delta if stands else 2.4
		if _wait <= 0.0:
			begin(_names[_random.randi() % _names.size()])
		return 0
	var before := _t
	_t += delta
	_quick = 1.0 - exp(-11.0 * delta)
	_quits = _quits or not stands
	var long: float = HABITS[habit]
	if _quits:
		_much = move_toward(_much, 0.0, delta * 4.0)
	else:
		_much = clampf(minf(_t, long - _t) * 2.4, 0.0, 1.0)
	if _t >= long or (_quits and _much <= 0.0):
		_last = habit
		habit = ""
		_wait = _random.randf_range(PAUSE.x, PAUSE.y)
		return 0
	if habit == "stamp" and stands and int(before / 0.42) != int(_t / 0.42):
		return 1 + int(_t / 0.42) % 2
	return 0


func begin(which: String) -> void:
	if which == _last:
		which = _names[(_names.find(which) + 1) % _names.size()]
	habit = which
	_t = 0.0
	_much = 0.0
	_quits = false


## How much the hands are busy with something else than their poles.
func busy() -> float:
	return 0.0 if habit in ["", "stamp", "lean"] else smoothstep(0.0, 1.0, _much)


## Changes the back and the head. Before the trunk is worked out.
func bend(f: Figure) -> void:
	if habit == "":
		return
	var much := smoothstep(0.0, 1.0, _much)
	var t := _t
	var turn := Vector2.ZERO  # of the head: aside, up
	match habit:
		"look_out":
			turn = Vector2(sin((t - 0.6) * 1.7) * 0.75, 0.04)
			f.bend += Vector3(0.05, sin((t - 0.6) * 1.7) * 0.30, 0.0) * much
		"stretch":
			var long := sin(clampf(t / 3.6, 0.0, 1.0) * PI)
			f.bend += Vector3(-0.30 * long, 0.0, sin(t * 1.9) * 0.14) * much
			f.hips.origin += Vector3(0.0, 0.012, -0.05 * long) * much
			turn = Vector2(0.0, 0.32 * long)
		"brush":
			var side := lerpf(1.0, -1.0, smoothstep(1.65, 2.15, t))
			turn = Vector2(0.50 * side, -0.35)
			f.bend += Vector3(0.10, 0.18 * side, 0.0) * much
		"warm":
			turn = Vector2(0.0, -0.28)
			f.bend += Vector3(0.16, sin(t * 2.0) * 0.06, 0.0) * much
			f.hips.origin.y -= 0.02 * much
		"goggles":
			turn = Vector2(0.10, -0.12 + sin(t * 9.0) * 0.03)
		"stamp":
			turn = Vector2(0.0, -0.25)
			f.bend.x += 0.10 * much
		"lean":
			turn = Vector2(sin(t * 0.9) * 0.35, 0.10)
			f.bend.x += 0.34 * much
			f.hips.origin += Vector3(0.0, -0.02, 0.07) * much
	var look := Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, turn.y)
	f.look = f.look.slerp(look, much)


## Puts the hands where they are needed. After the trunk is worked out.
func place_hands(f: Figure) -> void:
	if habit == "" or habit == "stamp":
		return
	var t := _t
	var from := f.shoulders()
	var head := f.bones[Figure.HEAD]
	var goals: Array[Vector3] = [f.hands[0], f.hands[1]]
	match habit:
		"look_out":
			goals[1] = head * Vector3(0.13, 0.13, -0.17)
		"stretch":
			var up := 0.56 + 0.02 * sin(t * 1.9)
			goals = [from * Vector3(-0.09, up, -0.02), from * Vector3(0.09, up, -0.02)]
		"brush":
			var i := 1 if t < 1.9 else 0
			var side := -1.0 if i == 1 else 1.0  # the arm that gets brushed
			var stroke := fposmod(t, 0.62) / 0.62
			goals[i] = from * Vector3(side * 0.20, 0.02 - 0.24 * stroke, -0.17 - 0.05 * stroke)
			goals[1 - i] = from * Vector3(side * 0.24, -0.34, -0.24)
		"warm":
			var rub := sin(t * 13.0) * 0.022 * smoothstep(1.7, 2.0, t)
			goals[0] = head * Vector3(-0.045, -0.06 - 0.10 * smoothstep(1.6, 2.0, t), -0.22 + rub)
			goals[1] = head * Vector3(0.045, -0.06 - 0.10 * smoothstep(1.6, 2.0, t), -0.22 - rub)
		"goggles":
			goals[1] = head * Vector3(0.13, 0.06, -0.12 + sin(t * 9.0) * 0.008)
			goals[0] = head * Vector3(-0.13, 0.06, -0.12 + sin(t * 9.0) * 0.008)
		"lean":
			goals = [from * Vector3(-0.17, -0.30, -0.36), from * Vector3(0.17, -0.30, -0.36)]
	var back := from.affine_inverse()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var much := smoothstep(0.0, 1.0, _much)
		_at[i] = back * goals[i] if much < 0.02 else _at[i].lerp(back * goals[i], _quick)
		goals[i] = from * _at[i]
		var way := f.hands[i].lerp(goals[i], much)
		# Round the body, not through it.
		way += Vector3(side * 0.10, 0.0, -0.08) * sin(much * PI)
		f.hands[i] = way
		f.elbows[i] = f.elbows[i].normalized().lerp(f.easy_elbow(i, way).normalized(), much)
