class_name PastimePoses
extends RefCounted
## How the body sits, lies and holds a mug. Each pastime is a row of poses: how to get there, then
## one after the other for as long as it lasts, and how to get up. The hips lead, the back follows,
## the head comes last, and hands end up exactly on what they hold.

## Parts of a pose. Metres and radians in the space of the figure, whose feet stand at the origin.
enum {
	HIPS,
	TURN,
	BEND,
	LOOK,
	FOOT_L,
	FOOT_R,
	TOE_L,
	TOE_R,
	KNEE_L,
	KNEE_R,
	HAND_L,
	HAND_R,
	ELBOW_L,
	ELBOW_R,
	FIST_L,
	FIST_R
}
enum { SHOULDERS, GROUND, HEAD }  # where hands are measured from

const PARTS := 16
## How soon each part gets where it should be, per second.
const QUICK: Array[float] = [
	9.0, 8.0, 7.0, 4.5, 11.0, 11.0, 9.0, 9.0, 8.0, 8.0, 9.0, 9.0, 8.0, 8.0, 8.0, 8.0
]
const MOUTH := Vector3(0.0, 0.015, -0.155)  # from the joint of the head
const SEAT := 0.50  # height of the hips on a bench

## Left out means: as when standing. "on" says where the hands are measured from.
const POSES := {
	"stand": {},
	"squat":
	{
		HIPS: Vector3(0.0, 0.56, 0.17),
		TURN: Vector3(-0.30, 0.0, 0.0),
		BEND: Vector3(0.62, -0.25, 0.0),
		LOOK: Vector3(-0.45, -0.45, 0.0),
		FOOT_L: Vector3(-0.14, 0.0, -0.08),
		FOOT_R: Vector3(0.15, 0.0, -0.02),
		HAND_L: Vector3(-0.20, -0.18, -0.38),
		HAND_R: Vector3(0.34, 0.10, 0.42),
		FIST_R: Vector3(0.2, -0.3, -1.0),
		"on": [SHOULDERS, GROUND]
	},
	"back":  # sitting in the snow, leaning on both hands
	{
		HIPS: Vector3(0.0, 0.115, 0.20),
		TURN: Vector3(0.30, 0.0, 0.0),
		BEND: Vector3(0.12, 0.0, 0.0),
		LOOK: Vector3(0.04, 0.0, 0.0),
		FOOT_L: Vector3(-0.15, 0.02, -0.52),
		FOOT_R: Vector3(0.17, 0.0, -0.34),
		TOE_L: Vector3(1.05, 0.25, 0.0),
		TOE_R: Vector3(0.12, -0.2, 0.0),
		HAND_L: Vector3(-0.29, 0.07, 0.50),
		HAND_R: Vector3(0.29, 0.07, 0.50),
		ELBOW_L: Vector3(-0.5, 0.0, 1.0),
		ELBOW_R: Vector3(0.5, 0.0, 1.0),
		FIST_L: Vector3(1.0, 0.0, 0.3),
		FIST_R: Vector3(-1.0, 0.0, 0.3),
		"on": [GROUND, GROUND]
	},
	"hug":  # arms around the knees
	{
		HIPS: Vector3(0.0, 0.115, 0.16),
		TURN: Vector3(-0.02, 0.0, 0.0),
		BEND: Vector3(0.46, 0.0, 0.0),
		LOOK: Vector3(0.0, 0.0, 0.0),
		FOOT_L: Vector3(-0.09, 0.0, -0.34),
		FOOT_R: Vector3(0.10, 0.0, -0.36),
		TOE_L: Vector3(0.0, 0.1, 0.0),
		TOE_R: Vector3(0.0, -0.1, 0.0),
		HAND_L: Vector3(-0.03, 0.33, -0.24),
		HAND_R: Vector3(0.05, 0.30, -0.26),
		ELBOW_L: Vector3(-1.0, -0.3, 0.0),
		ELBOW_R: Vector3(1.0, -0.3, 0.0),
		FIST_L: Vector3(0.2, -1.0, 0.2),
		FIST_R: Vector3(-0.2, -1.0, 0.2),
		"on": [GROUND, GROUND]
	},
	"easy":  # one hand behind, the other arm on a knee
	{
		HIPS: Vector3(0.0, 0.115, 0.18),
		TURN: Vector3(0.16, 0.10, 0.04),
		BEND: Vector3(0.18, -0.12, 0.0),
		LOOK: Vector3(0.03, 0.10, 0.0),
		FOOT_L: Vector3(-0.12, 0.0, -0.32),
		FOOT_R: Vector3(0.22, 0.03, -0.56),
		TOE_L: Vector3(0.0, 0.1, 0.0),
		TOE_R: Vector3(1.15, -0.35, 0.0),
		HAND_L: Vector3(-0.13, 0.43, -0.28),
		HAND_R: Vector3(0.31, 0.07, 0.42),
		ELBOW_L: Vector3(-0.8, -0.6, 0.2),
		ELBOW_R: Vector3(0.6, 0.0, 1.0),
		FIST_L: Vector3(0.5, -0.3, -1.0),
		FIST_R: Vector3(-1.0, 0.0, 0.3),
		"on": [GROUND, GROUND]
	},
	"elbows":
	{
		HIPS: Vector3(0.0, 0.105, 0.16),
		TURN: Vector3(0.85, 0.0, 0.0),
		BEND: Vector3(0.25, 0.0, 0.0),
		LOOK: Vector3(0.15, 0.0, 0.0),
		FOOT_L: Vector3(-0.13, 0.0, -0.34),
		FOOT_R: Vector3(0.14, 0.03, -0.62),
		TOE_R: Vector3(1.2, -0.2, 0.0),
		HAND_L: Vector3(-0.27, 0.07, 0.26),
		HAND_R: Vector3(0.27, 0.07, 0.26),
		ELBOW_L: Vector3(-0.3, -1.0, 0.4),
		ELBOW_R: Vector3(0.3, -1.0, 0.4),
		FIST_L: Vector3(1.0, 0.0, 0.0),
		FIST_R: Vector3(-1.0, 0.0, 0.0),
		"on": [GROUND, GROUND]
	},
	"lie":  # hands behind the head
	{
		HIPS: Vector3(0.0, 0.10, 0.16),
		TURN: Vector3(1.24, 0.0, 0.0),
		BEND: Vector3(0.10, 0.0, 0.0),
		LOOK: Vector3(0.92, 0.0, 0.0),
		FOOT_L: Vector3(-0.12, 0.0, -0.26),
		FOOT_R: Vector3(0.12, 0.03, -0.64),
		TOE_R: Vector3(1.3, -0.35, 0.0),
		HAND_L: Vector3(-0.10, 0.09, 0.11),
		HAND_R: Vector3(0.10, 0.07, 0.12),
		ELBOW_L: Vector3(-1.0, 0.1, 0.5),
		ELBOW_R: Vector3(1.0, 0.1, 0.5),
		FIST_L: Vector3(0.0, 1.0, 0.3),
		FIST_R: Vector3(0.0, 1.0, 0.3),
		"on": [HEAD, HEAD]
	},
	"dream":  # both legs long, crossed at the ankles
	{
		HIPS: Vector3(0.0, 0.10, 0.16),
		TURN: Vector3(1.24, 0.0, 0.0),
		BEND: Vector3(0.10, 0.0, 0.0),
		LOOK: Vector3(1.05, 0.25, 0.0),
		FOOT_L: Vector3(0.05, 0.02, -0.66),
		FOOT_R: Vector3(0.00, 0.14, -0.63),
		TOE_L: Vector3(1.3, 0.2, 0.0),
		TOE_R: Vector3(1.25, -0.1, 0.0),
		HAND_L: Vector3(-0.10, 0.09, 0.11),
		HAND_R: Vector3(0.10, 0.07, 0.12),
		ELBOW_L: Vector3(-1.0, 0.1, 0.5),
		ELBOW_R: Vector3(1.0, 0.1, 0.5),
		FIST_L: Vector3(0.0, 1.0, 0.3),
		FIST_R: Vector3(0.0, 1.0, 0.3),
		"on": [HEAD, HEAD]
	},
	"angel":
	{
		HIPS: Vector3(0.0, 0.09, 0.16),
		TURN: Vector3(1.36, 0.0, 0.0),
		BEND: Vector3(0.0, 0.0, 0.0),
		LOOK: Vector3(1.30, 0.0, 0.0),
		TOE_L: Vector3(1.35, 0.0, 0.0),
		TOE_R: Vector3(1.35, 0.0, 0.0),
		"on": [GROUND, GROUND]
	},
	"lower":  # bending down to a seat behind
	{
		HIPS: Vector3(0.0, 0.70, 0.22),
		TURN: Vector3(-0.42, 0.0, 0.0),
		BEND: Vector3(0.50, -0.15, 0.0),
		LOOK: Vector3(-0.35, -0.30, 0.0),
		HAND_L: Vector3(-0.16, 0.58, 0.06),
		HAND_R: Vector3(0.30, 0.47, 0.40),
		FIST_R: Vector3(-0.3, 0.0, -1.0),
		"on": [GROUND, GROUND]
	},
	"sit":
	{
		HIPS: Vector3(0.0, SEAT, 0.42),
		TURN: Vector3(0.02, 0.0, 0.0),
		BEND: Vector3(0.10, 0.0, 0.0),
		FOOT_L: Vector3(-0.13, 0.0, -0.02),
		FOOT_R: Vector3(0.14, 0.0, -0.05),
		HAND_L: Vector3(-0.13, 0.575, 0.14),
		HAND_R: Vector3(0.13, 0.575, 0.14),
		ELBOW_L: Vector3(-0.8, -0.3, 0.5),
		ELBOW_R: Vector3(0.8, -0.3, 0.5),
		FIST_L: Vector3(0.9, -0.2, -0.2),
		FIST_R: Vector3(-0.9, -0.2, -0.2),
		"on": [GROUND, GROUND]
	},
	"lean":  # elbows on the knees
	{
		HIPS: Vector3(0.0, SEAT, 0.40),
		TURN: Vector3(-0.22, 0.0, 0.0),
		BEND: Vector3(0.62, 0.0, 0.0),
		LOOK: Vector3(0.02, 0.0, 0.0),
		FOOT_L: Vector3(-0.17, 0.0, 0.0),
		FOOT_R: Vector3(0.18, 0.0, 0.04),
		HAND_L: Vector3(-0.045, 0.50, -0.15),
		HAND_R: Vector3(0.045, 0.49, -0.13),
		ELBOW_L: Vector3(-0.5, -1.0, 0.3),
		ELBOW_R: Vector3(0.5, -1.0, 0.3),
		FIST_L: Vector3(0.9, -0.3, -0.2),
		FIST_R: Vector3(-0.9, -0.3, -0.2),
		"on": [GROUND, GROUND]
	},
	"loll":  # leaning back, legs long, an arm along the back of the bench
	{
		HIPS: Vector3(0.0, SEAT, 0.34),
		TURN: Vector3(0.24, 0.0, 0.0),
		BEND: Vector3(0.02, 0.10, 0.0),
		LOOK: Vector3(0.06, 0.15, 0.0),
		FOOT_L: Vector3(-0.03, 0.02, -0.40),
		FOOT_R: Vector3(0.05, 0.10, -0.43),
		TOE_L: Vector3(0.75, 0.0, 0.0),
		TOE_R: Vector3(0.85, -0.15, 0.0),
		HAND_L: Vector3(-0.50, 0.82, 0.62),
		HAND_R: Vector3(0.10, 0.60, 0.12),
		ELBOW_L: Vector3(-0.4, -0.7, 0.6),
		ELBOW_R: Vector3(0.8, -0.3, 0.5),
		FIST_L: Vector3(0.2, -0.4, -1.0),
		FIST_R: Vector3(-0.9, -0.2, -0.2),
		"on": [GROUND, GROUND]
	},
	"table":  # arms on the table
	{
		HIPS: Vector3(0.0, SEAT, 0.40),
		TURN: Vector3(-0.10, 0.0, 0.0),
		BEND: Vector3(0.30, 0.0, 0.0),
		LOOK: Vector3(0.0, 0.0, 0.0),
		FOOT_L: Vector3(-0.13, 0.0, 0.02),
		FOOT_R: Vector3(0.14, 0.0, -0.06),
		HAND_L: Vector3(0.02, 0.69, -0.06),
		HAND_R: Vector3(0.10, 0.69, -0.02),
		ELBOW_L: Vector3(-1.0, -0.3, 0.2),
		ELBOW_R: Vector3(1.0, -0.3, 0.2),
		FIST_L: Vector3(0.3, 0.0, -1.0),
		FIST_R: Vector3(-0.3, 0.0, -1.0),
		"on": [GROUND, GROUND]
	},
	"chair":  # in a deck chair, hands on the belly
	{
		HIPS: Vector3(0.0, 0.42, 0.09),
		TURN: Vector3(0.66, 0.0, 0.0),
		BEND: Vector3(0.04, 0.0, 0.0),
		LOOK: Vector3(0.24, 0.0, 0.0),
		FOOT_L: Vector3(-0.09, 0.42, -0.76),
		FOOT_R: Vector3(0.10, 0.42, -0.75),
		TOE_L: Vector3(1.05, 0.18, 0.0),
		TOE_R: Vector3(1.05, -0.18, 0.0),
		KNEE_L: Vector3(0.0, 1.0, 0.0),
		KNEE_R: Vector3(0.0, 1.0, 0.0),
		HAND_L: Vector3(-0.05, 0.70, 0.02),
		HAND_R: Vector3(0.06, 0.68, 0.0),
		ELBOW_L: Vector3(-1.0, -0.2, 0.2),
		ELBOW_R: Vector3(1.0, -0.2, 0.2),
		FIST_L: Vector3(0.6, -0.2, -0.8),
		FIST_R: Vector3(-0.6, -0.2, -0.8),
		"on": [GROUND, GROUND]
	},
	"doze":  # the same with the hands behind the head
	{
		HIPS: Vector3(0.0, 0.42, 0.09),
		TURN: Vector3(0.66, 0.0, 0.0),
		BEND: Vector3(0.0, 0.0, 0.0),
		LOOK: Vector3(0.34, 0.12, 0.0),
		FOOT_L: Vector3(-0.02, 0.42, -0.76),
		FOOT_R: Vector3(0.05, 0.50, -0.74),
		TOE_L: Vector3(1.05, 0.1, 0.0),
		TOE_R: Vector3(1.1, -0.1, 0.0),
		KNEE_L: Vector3(0.0, 1.0, 0.0),
		KNEE_R: Vector3(0.0, 1.0, 0.0),
		HAND_L: Vector3(-0.10, 0.09, 0.11),
		HAND_R: Vector3(0.10, 0.07, 0.12),
		ELBOW_L: Vector3(-1.0, 0.2, 0.1),
		ELBOW_R: Vector3(1.0, 0.2, 0.1),
		FIST_L: Vector3(0.0, 1.0, 0.3),
		FIST_R: Vector3(0.0, 1.0, 0.3),
		"on": [HEAD, HEAD]
	},
	"reach":  # for a mug on the counter
	{
		HIPS: Vector3(0.0, 0.92, -0.03),
		TURN: Vector3(-0.05, 0.10, 0.0),
		BEND: Vector3(0.24, 0.12, 0.0),
		LOOK: Vector3(-0.45, -0.15, 0.0),
		HAND_R: Vector3(0.16, 0.92, -0.32),
		FIST_R: Vector3(0.0, -1.0, 0.0),
		HAND_L: Vector3(-0.20, 0.86, -0.20),
		FIST_L: Vector3(0.9, 0.0, -0.3),
		"on": [GROUND, GROUND]
	},
	"pull_up":  # both hands high on the rope
	{
		HIPS: Vector3(0.0, 0.94, -0.06),
		TURN: Vector3(0.04, 0.0, 0.0),
		BEND: Vector3(-0.14, 0.0, 0.0),
		LOOK: Vector3(0.62, 0.0, 0.0),
		FOOT_L: Vector3(-0.13, 0.0, 0.04),
		FOOT_R: Vector3(0.13, 0.0, -0.14),
		TOE_L: Vector3(-0.35, 0.1, 0.0),
		"on": [GROUND, GROUND]
	},
	"pull_down":  # with the whole weight
	{
		HIPS: Vector3(0.0, 0.70, 0.12),
		TURN: Vector3(-0.15, 0.0, 0.0),
		BEND: Vector3(0.52, 0.0, 0.0),
		LOOK: Vector3(0.10, 0.0, 0.0),
		FOOT_L: Vector3(-0.13, 0.0, 0.10),
		FOOT_R: Vector3(0.13, 0.0, -0.14),
		"on": [GROUND, GROUND]
	},
}
## How to get there: pose, seconds to go over to it, seconds to stay.
const BEGIN := {
	Pastime.Kind.SNOW: [["squat", 0.50, 0.05], ["back", 0.45, 6.0]],
	Pastime.Kind.BENCH: [["lower", 0.42, 0.0], ["sit", 0.38, 3.0]],
	Pastime.Kind.TABLE: [["lower", 0.42, 0.0], ["table", 0.45, 6.0]],
	Pastime.Kind.CHAIR: [["lower", 0.40, 0.0], ["chair", 0.65, 7.0]],
	Pastime.Kind.TAKE: [["reach", 0.42, 0.25], ["stand", 0.4, 9.0]],
	Pastime.Kind.BELL: [["pull_up", 0.55, 0.25]],
}
const LATER := {
	Pastime.Kind.SNOW: ["hug", "easy", "back"],
	Pastime.Kind.BENCH: ["loll", "lean", "sit"],
	Pastime.Kind.TABLE: ["table", "sit"],
	Pastime.Kind.CHAIR: ["doze", "chair"],
}

const PULLS: Array[float] = [0.75, 2.85, 4.95]  # when to pull the rope: the bell swings in 2.1 s
const PULL := 0.85  # seconds down and up again

static var _made := {}

var body: RiderBody
## Tells where the rope of the bell is for a pull from 0 to 1.
var rope := Callable()

var _now := PackedVector3Array()
var _hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from := "stand"
var _to := "stand"
var _travel := 0.3
var _stay := 1.0
var _since := 0.0
var _todo: Array = []  # poses still to come before the usual ones
var _turn := 0  # which of the usual ones comes next
var _is_up := false  # getting up
var _is_down := false  # lying in the snow
var _is_angel := false
var _time := 0.0


func _init(of: RiderBody) -> void:
	body = of
	if _made.is_empty():
		for id: String in POSES:
			_made[id] = _read(POSES[id])


static func _read(pose: Dictionary) -> PackedVector3Array:
	var out: PackedVector3Array = [
		Vector3(0.0, 0.92, 0.0),
		Vector3.ZERO,
		Vector3(0.04, 0.0, 0.0),
		Vector3(-0.05, 0.0, 0.0),
		Vector3(-0.11, 0.0, 0.0),
		Vector3(0.11, 0.0, 0.0),
		Vector3(0.0, 0.18, 0.0),
		Vector3(0.0, -0.18, 0.0),
		Vector3(-0.15, 0.4, -1.0),
		Vector3(0.15, 0.4, -1.0),
		Vector3(-0.27, -0.42, -0.10),
		Vector3(0.27, -0.42, -0.10),
		Vector3(-0.55, -0.5, 0.7),
		Vector3(0.55, -0.5, 0.7),
		Vector3(0.1, -0.5, -1.0),
		Vector3(-0.1, -0.5, -1.0)
	]
	for i in PARTS:
		if i in pose:
			out[i] = pose[i]
	return out


func begin() -> void:
	_now = (_made["stand"] as PackedVector3Array).duplicate()
	for i in 2:
		_hands[i] = body.figure.hands[i]
	_from = "stand"
	_to = "stand"
	_travel = 0.01
	_stay = 0.0
	_since = 0.0
	_is_up = false
	_is_down = false
	_is_angel = false
	_todo = (BEGIN[body.rider.pastime.kind] as Array).duplicate()
	_turn = 0


func pose(delta: float) -> void:
	_time += delta
	_since += delta
	_choose()
	var a: PackedVector3Array = _made[_from]
	var b: PackedVector3Array = _made[_to]
	var t := smoothstep(0.0, 1.0, clampf(_since / _travel, 0.0, 1.0))
	var rings := body.rider.pastime.kind == Pastime.Kind.BELL and not _is_up and rope.is_valid()
	if rings and body.rider.pastime.time > PULLS[0]:
		a = _made["pull_up"]
		b = _made["pull_down"]
		t = pull()
	var hurry := 1.7 if _is_up else 1.0
	for i in PARTS:
		if i != HAND_L and i != HAND_R:
			_now[i] = _now[i].lerp(a[i].lerp(b[i], t), 1.0 - exp(-QUICK[i] * 1.35 * hurry * delta))
	if _is_angel:
		_spread(delta)
	_set_body()
	var figure := body.figure
	figure.solve_trunk()
	var places := figure.shoulders()
	for i in 2:
		var hand := _hand_at(_from, a[HAND_L + i], i, places).lerp(
			_hand_at(_to, b[HAND_L + i], i, places), t
		)
		if _is_angel:
			hand = _angel_hand(i)
		_hands[i] = _hands[i].lerp(hand, 1.0 - exp(-13.0 * hurry * delta))
		figure.hands[i] = _hands[i]
		figure.elbows[i] = _now[ELBOW_L + i]
		figure.poles[i] = _now[FIST_L + i]
	figure.solve_limbs()
	if rings:
		var there: Vector3 = body.frame().affine_inverse() * (rope.call(pull()) as Vector3)
		var close := smoothstep(0.15, 0.65, body.rider.pastime.time)
		for i in 2:
			var hand := there + Vector3.UP * (0.10 * i - 0.05)
			grab(i, fist_of(figure, i).origin.lerp(hand, close), Vector3.DOWN)


## How far the rope is pulled down just now, 0 to 1.
func pull() -> float:
	for from in PULLS:
		var t := (body.rider.pastime.time - from) / PULL
		if t > 0.0 and t < 1.0 and body.rider.pastime.leaving < 0.0:
			return pow(sin(smoothstep(0.0, 1.0, t) * PI), 1.4)
	return 0.0


func _choose() -> void:
	var pastime := body.rider.pastime
	if pastime.leaving >= 0.0 and not _is_up:
		_is_up = true
		_is_angel = false
		_todo.clear()
		var is_low := pastime.kind == Pastime.Kind.SNOW
		if _is_down:
			_todo = [["hug", 0.24, 0.0], ["squat", 0.24, 0.0]]
		elif is_low or pastime.is_rest():
			_todo = [["squat" if is_low else "lower", 0.18, 0.0]]
		_todo.append(["stand", 0.24, 9.0])
		_next()
	elif pastime.lying >= 0.0 and not _is_down and not _is_up:
		_is_down = true
		_todo = [["elbows", 0.9, 0.5], ["lie", 1.2, 13.0]]
		_turn = 0
		_next()
	elif pastime.sweeping >= 0.0 and not _is_angel and not _is_up:
		_is_angel = true
		_todo = [["angel", 0.6, INF]]
		_next()
	elif _since > _travel + _stay:
		_next()


func _next() -> void:
	_from = _to
	_since = 0.0
	if _todo.is_empty():
		var kind := body.rider.pastime.kind
		var usual: Array = ["dream", "lie"] if _is_down else LATER.get(kind, ["stand"])
		_to = usual[_turn % usual.size()]
		_turn += 1
		_travel = 1.7
		_stay = 7.0 + 3.0 * sin(_time)
		return
	var step: Array = _todo.pop_front()
	_to = step[0]
	_travel = step[1]
	_stay = step[2]


func _set_body() -> void:
	var figure := body.figure
	figure.has_poles = false
	# Up is up, also on a slope, unless you lie on it.
	var sky := body.basis.transposed() * Vector3.UP
	var tilt := atan2(sky.z, sky.y) * clampf(1.2 - _now[TURN].x, 0.0, 1.0)
	var turn := _now[TURN] + Vector3(tilt * 0.75, 0.0, 0.0)
	var breath := sin(_time * 1.6)
	figure.hips = Transform3D(Basis.from_euler(turn), _now[HIPS] + body._hips.at * 0.3)
	figure.bend = _now[BEND] + Vector3(0.014 * breath, 0.0, 0.0)
	var wander := Vector3(
		sin(_time * 0.37) * 0.05, sin(_time * 0.43) * 0.24 + sin(_time * 0.29 + 1.0) * 0.20, 0.0
	)
	var look := _now[LOOK] + wander * (0.35 if _is_down else 1.0) + Vector3(tilt * 0.6, 0.0, 0.0)
	figure.look = Basis.from_euler(look)
	for i in 2:
		var idle := Vector3(sin(_time * 1.3 + i * 2.0) * 0.05, sin(_time * 0.9 + i) * 0.05, 0.0)
		var toe := _now[TOE_L + i]
		if toe.x < 0.3:
			idle = Vector3.ZERO  # it stands on the ground
		figure.feet[i] = Transform3D(Basis.from_euler(toe + idle), _now[FOOT_L + i])
		figure.knees[i] = _now[KNEE_L + i]


func _hand_at(id: String, at: Vector3, i: int, shoulders: Transform3D) -> Vector3:
	var on: Array = (POSES[id] as Dictionary).get("on", [SHOULDERS, SHOULDERS])
	match int(on[i]):
		GROUND:
			return at
		HEAD:
			return body.figure.bones[Figure.HEAD] * at
	return shoulders * at


## Arms and legs of a snow angel sweep over the snow.
func _spread(delta: float) -> void:
	var open := 0.07 + 0.42 * body.rider.pastime.angel_open()
	var quick := 1.0 - exp(-14.0 * delta)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var foot := Vector3(side * (0.07 + sin(open) * 0.78), 0.03, 0.16 - cos(open) * 0.80)
		_now[FOOT_L + i] = _now[FOOT_L + i].lerp(foot, quick)
		_now[TOE_L + i].y = -side * (0.2 + open)
		_now[ELBOW_L + i] = Vector3(side, 0.0, 0.3)


func _angel_hand(i: int) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	var a := 0.45 + 1.95 * body.rider.pastime.angel_open()
	return Vector3(side * (0.17 + sin(a) * 0.46), 0.07, 0.56 - cos(a) * 0.46)


# --- Holding things ------------------------------------------------------------------------------


## Moves a hand so that its fist, not its wrist, is at a place in the space of the figure.
func grab(i: int, at: Vector3, fist: Vector3) -> void:
	var figure := body.figure
	figure.poles[i] = fist
	var goal := at
	for k in 2:
		figure.hands[i] = goal
		figure.solve_limbs()
		goal += at - fist_of(figure, i).origin
	figure.hands[i] = goal
	figure.solve_limbs()
	_hands[i] = goal


## The inside of a fist; what it holds points along y.
static func fist_of(figure: Figure, i: int) -> Transform3D:
	var s := Figure.LEFT if i == 0 else Figure.RIGHT
	var hand := figure.bones[s + Figure.HAND]
	return Transform3D(
		hand.basis, hand * (Figure.rest[s + Figure.POLE] - Figure.rest[s + Figure.HAND])
	)
