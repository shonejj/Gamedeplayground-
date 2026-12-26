class_name Skier
extends RefCounted
## Somebody skiing down a run, over and over. They swing around its middle, make way for the player
## when they can, wave when it was close, and go down when it was too close.

enum Act { SKI, WAVE, WOBBLE, TUMBLE, RISE }
const MOVE: Array[String] = ["carve", "wave", "wobble", "tumble", "rise"]
const ON_BOARD: Array[String] = [
	"board_carve", "board_wave", "board_wobble", "board_fall", "board_rise"
]

## Beginners in a ski school.
const IN_PLOUGH: Array[String] = ["plough", "wave", "wobble", "tumble", "rise"]

const WIGGLE := 0.085  # radians of a turn for each metre downhill
const HARD := 6.5  # hit faster than this, people fall
const SOFT := 1.6
const ROOM := 2.6  # metres they would like to keep from others
const GRAVITY := 9.8
const FADE := 0.22  # seconds from one movement into the next

var line: SkiLine
var along: float
var pace: float
var sway: float
var phase: float
var style: int
var lane := -1  # where its tracks are drawn, or -1
var number := 0  # among those with a sledge
var greeted := 0.0

var act := Act.SKI
var moves := MOVE  # how each act looks
var place := Transform3D.IDENTITY
var size := 1.0
## How fast it really moves.
var velocity := Vector3.ZERO
var is_seen := false
var five: HighFive  # while clapping hands with the player
var tall := 1.0  # children are smaller
var leader: Skier  # of a ski school
var behind := 0.0  # metres behind the leader
var clock := 0.0  # when it was last moved

var _time := 0.0  # since this act began
var _waves := 0.0
var _quick := 1.0  # share of the usual pace
var _aside := 0.0  # metres beside the usual path, to the right
var _drift := Vector3.ZERO  # how far a knock has thrown it off its path
var _slide := Vector3.ZERO
var _turn := Basis.IDENTITY
var _from := Color()  # the pose before this act


func pose() -> Color:
	if five:
		return five.pose()
	var now := _pose_of(act, _time)
	if _time < FADE and _from.a >= 0.0 and act != Act.RISE:
		return People.between(_from, now, _time / FADE)
	return now


func _pose_of(what: Act, time: float) -> Color:
	var move := moves[what]
	if what == Act.SKI:
		return People.moment(move, rhythm(), style)
	var long: float = People.MOVES[move][1]
	if what == Act.WAVE:
		return People.moment(move, time / long, style)
	return People.moment_once(move, time / long, style)


## Where in its pair of turns it is, 0 to 1 for each pair.
func rhythm() -> float:
	return (along * WIGGLE + phase) / TAU


func start(what: Act) -> void:
	_from = five.pose() if five else _pose_of(act, _time)
	act = what
	_time = 0.0


## Out of sight: simply along the path, standing the way move() goes on from.
func pass_by(delta: float, land: Land) -> void:
	_go(delta)
	act = Act.SKI
	_time = 1.0
	_drift = Vector3.ZERO
	_aside = 0.0
	var found := _path()
	var at := found[0]
	at.y = land.height_at(at.x, at.z)
	velocity = found[1] * pace
	_turn = facing(found[1], land.normal_at(at.x, at.z, 2.0))
	place = Transform3D(_turn.scaled_local(Vector3.ONE * size), at)


## In the picture or close to the player: every movement counts.
func move(delta: float, land: Land, rider: Rider) -> void:
	_time += delta
	greeted -= delta
	var before := place.origin
	var up: Vector3
	if act == Act.TUMBLE or act == Act.RISE:
		var at := before + _slide * delta
		_slide = _slide.move_toward(Vector3.ZERO, _slide.length() * 1.2 * delta + 1.6 * delta)
		at.y = land.height_at(at.x, at.z)
		up = land.normal_at(at.x, at.z, 2.0)
		place.origin = at
		_turn = _turn.slerp(facing(-_turn.z, up), 1.0 - exp(-6.0 * delta))
		if act == Act.TUMBLE and _time > People.MOVES.tumble[1] + 0.35:
			start(Act.RISE)
		elif act == Act.RISE and _time > People.MOVES.rise[1]:
			_drift = place.origin - _path()[0]
			_quick = 0.0
			start(Act.SKI)
	else:
		_give_way(delta, rider)
		_go(delta)
		_quick = move_toward(_quick, _wanted_pace(rider), delta * 0.8)
		_drift = _drift.move_toward(Vector3.ZERO, (0.4 + _drift.length() * 0.35) * _quick * delta)
		var found := _path()
		var at := found[0] + _drift
		at.y = land.height_at(at.x, at.z)
		up = land.normal_at(at.x, at.z, 2.0)
		place.origin = at
		_turn = _turn.slerp(facing(found[1], up), 1.0 - exp(-9.0 * delta))
		if act != Act.SKI and _time > (1.5 if act == Act.WAVE else People.MOVES.wobble[1]):
			start(Act.SKI)
	velocity = (place.origin - before).limit_length(pace * 1.5) / maxf(delta, 0.001)
	velocity = velocity.limit_length(pace * 1.5)
	place.basis = _turn.scaled_local(Vector3.ONE * size)


## The player ran into it. out: from it to the player. hard: how fast they came together.
## Returns whether it falls.
func hit(out: Vector3, hard: float) -> bool:
	if act == Act.TUMBLE:
		return false
	if hard > HARD:
		_slide = (velocity * 0.55 - out * hard * 0.55).limit_length(8.0)
		_slide.y = 0.0
		_turn = facing(_slide, Vector3.UP)
		start(Act.TUMBLE)
		return true
	_drift -= out * 0.5
	if act != Act.WOBBLE and hard > SOFT:
		_quick *= 0.6
		start(Act.WOBBLE)
	return false


func greet() -> void:
	greeted = 12.0
	if act == Act.SKI:
		start(Act.WAVE)


func after_five(is_happy: bool) -> void:
	greeted = 40.0 if is_happy else 12.0
	if is_up():
		start(Act.WAVE)
	five = null


func is_up() -> bool:
	return act != Act.TUMBLE and act != Act.RISE


func _go(delta: float) -> void:
	var late := leader.along - behind - along if leader else 0.0
	var hurry := clampf(1.0 + late * 0.15, 0.3, 1.7) if absf(late) < 40.0 else 1.0
	along += pace * _quick * hurry * delta
	if along > line.length - 4.0:
		along = 0.0
		_aside = 0.0
		_drift = Vector3.ZERO
	# People ski in and out of view at the ends of a run instead of popping up.
	size = clampf(minf(along, line.length - 4.0 - along) / 10.0, 0.001, 1.0) * tall


func _path() -> Array[Vector3]:
	var found := line.at(along, sway, along * WIGGLE + phase, WIGGLE)
	found[0] += found[1].cross(Vector3.UP) * _aside
	return found


static func facing(ahead: Vector3, up: Vector3) -> Basis:
	var flat := ahead - up * ahead.dot(up)
	return Basis.looking_at(flat if flat.length() > 0.01 else Vector3.FORWARD, up)


## Look where the player will be in a moment, and lean the other way in time.
func _give_way(delta: float, rider: Rider) -> void:
	var to := (rider.position - place.origin) * Vector3(1.0, 0.0, 1.0)
	var coming := (rider.velocity - velocity) * Vector3(1.0, 0.0, 1.0)
	var goal := 0.0
	if to.length() < 22.0 and absf(rider.position.y - place.origin.y) < 4.0:
		var when := clampf(-to.dot(coming) / maxf(coming.length_squared(), 0.1), 0.0, 1.8)
		var closest := to + coming * when
		var room := HighFive.APART if five else ROOM
		if closest.length() < room or five:
			var right := _turn.x
			var side := closest.dot(right)
			goal = _aside - (signf(side) if absf(side) > 0.05 else 1.0) * (room - absf(side))
			goal = clampf(goal, -6.0, 6.0)
	# Nobody has eyes in the back of their head: they notice late who comes from behind.
	var sees := to.dot(-_turn.z) > -0.3 * to.length()
	var quick := 0.8 if goal == 0.0 else (2.4 if sees or five else 0.7)
	_aside = move_toward(_aside, goal, quick * delta)


func _wanted_pace(rider: Rider) -> float:
	var to := rider.position - place.origin
	var ahead := to.dot(-_turn.z)
	if five:
		return clampf(rider.velocity.dot(-_turn.z) / pace, 0.6, 1.0) if ahead < 1.0 else 1.0
	var is_blocked := ahead > 0.0 and ahead < 9.0 and absf(to.dot(_turn.x)) < 1.4
	if is_blocked and rider.velocity.dot(-_turn.z) < pace * _quick:
		return 0.35
	return 1.0
