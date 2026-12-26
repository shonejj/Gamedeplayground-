class_name HighFive
extends RefCounted
## The player and somebody friendly clap their hands together.
##
## The other one turns, comes closer and holds up a hand. When the two are about to be closest, both
## arms strike towards one common point that moves along with both of them, so that the palms are at
## the same place in the same moment. When they cannot reach each other, the other one just waves.

## The palms have met here.
signal clapped(at: Vector3)

enum Step { NONE, OFFER, STRIKE, TOUCH, RECOIL }

const REACH := 0.60 * People.SIZE  # metres from a shoulder to the wrist of a stretched arm
const PALM := Vector3(0.022, 0.0, 0.11) * People.SIZE  # out of the wrist: thickness, along the hand
const APART := 1.2  # metres between two people who clap hands
const STRIKES := 0.30  # seconds
const TOUCHES := 0.07
const BOUNCES := 0.42
const LONGEST := 2.6  # seconds a hand is held up
const REST := 9.0  # seconds before somebody else offers
const FASTEST := 8.0  # metres per second they may pass each other
const LEG := 0.26  # seconds for one step

var step := Step.NONE
## Skier or Idlers.Person, or null.
var who: Object
## Where the palms are, the player's first, and how far they are apart.
var palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var gap := INF

var _land: Land
var _rider: Rider
var _body: RiderBody
var _figure := Figure.new()
var _style := 0
var _time := 0.0  # since this step began
var _age := 0.0
var _rest := 0.0
var _arms: Array[int] = [1, 1]  # which arm: 0 left, 1 right
var _raised := PackedFloat32Array([0.0, 0.0])
var _old: Array[Transform3D] = []
var _feet: Array[Transform3D] = [Transform3D(), Transform3D()]  # of somebody in boots
var _from: Array[Transform3D] = [Transform3D(), Transform3D()]
var _in_air := PackedFloat32Array([-1.0, -1.0])
var _slides := 0.0
var _me := Vector3.ZERO
var _speed := Vector3.ZERO


func _init(land: Land, rider: Rider, body: RiderBody) -> void:
	_land = land
	_rider = rider
	_body = body


## Whether this very person is busy with it.
func is_with(one: Object) -> bool:
	return who == one and step != Step.NONE


func can_begin(asked: bool) -> bool:
	return (
		step == Step.NONE
		and (_rest <= 0.0 or asked)
		and _rider.is_physics_processing()
		and _rider.on_snow()
		and _rider.afoot.ascent.mode == Ascent.Mode.NONE
		and _rider.gear.kind != Gear.Kind.SLEDGE
	)


## Whether somebody there, moving like this, will soon be close enough. steps: how far they can come
## towards the player.
func suits(at: Vector3, velocity: Vector3, steps: float) -> bool:
	var to := at - _rider.position
	if absf(to.y) > 0.9 or to.length_squared() > 81.0:
		return false
	to.y = 0.0
	var way := (velocity - _rider.velocity) * Vector3(1, 0, 1)
	var quick := way.length()
	if quick > FASTEST:
		return false
	var when := clampf(-to.dot(way) / maxf(quick * quick, 0.01), 0.0, 1.5)
	if quick > 1.0 and when < 0.5:
		return false
	var least := (to + way * when).length()
	return least < 1.5 + steps and least > 0.3


## Hold up a hand. who_is: Skier or Idlers.Person, base: how the body is now.
func offer(who_is: Object, move: String, t: float) -> void:
	who = who_is
	step = Step.OFFER
	_time = 0.0
	_age = 0.0
	_raised[1] = 0.0
	Moves.pose(move, _figure, t)
	_old = _figure.bones.duplicate()
	_style = who.style
	var frame := _frame_of()
	for i in 2:
		_feet[i] = frame.orthonormalized() * _figure.feet[i]
		_feet[i].origin = frame * _figure.feet[i].origin
		_in_air[i] = -1.0
	var to := frame.origin - _rider.position
	var way: Vector3 = who.velocity if who is Skier else Vector3.ZERO
	way = (way - _rider.velocity) * Vector3(1, 0, 1)
	var when := clampf(-to.dot(way) / maxf(way.length_squared(), 0.01), 0.0, 1.5)
	to = (to + way * when) * Vector3(1, 0, 1)
	# The arm on the side where the other one will be. Straight ahead it is the right one.
	_arms[0] = 0 if to.dot(_right_of(_rider.visible_heading)) < -to.length() * 0.35 else 1
	_arms[1] = 1
	if who is Skier:
		_arms[1] = 0 if -to.dot(frame.basis.x.normalized()) < -to.length() * 0.35 else 1


static func _right_of(heading: float) -> Vector3:
	return Vector3(cos(heading), 0.0, -sin(heading))


func pose() -> Color:
	return People.live(_style)


## Once for every picture, after everybody has moved.
func advance(delta: float) -> void:
	_rest -= delta
	_speed = (_rider.visible_position - _me) / maxf(delta, 0.001)
	_me = _rider.visible_position
	if step == Step.NONE:
		_raised[0] = move_toward(_raised[0], 0.0, delta * 2.5)
		if _raised[0] > 0.0 and _rider.on_snow():
			_reach_player(_ready_spot(0), Vector3.ZERO, smoothstep(0.0, 1.0, _raised[0]))
			_body.figure.show()
		return
	_time += delta
	_age += delta
	if not (_rider.on_snow() and _is_there()):
		_give_up()
		return
	if who is Idlers.Person:
		_come_closer(delta)
	_choose_step()
	if step == Step.NONE:
		return
	_raised[1] = move_toward(_raised[1], 1.0, delta * 3.2)
	if _age > 0.12:
		_raised[0] = move_toward(_raised[0], 1.0, delta * 3.4)
	_draw()
	if step == Step.TOUCH and _time == 0.0:
		clapped.emit((palms[0] + palms[1]) * 0.5)


## Whether the other one still stands.
func _is_there() -> bool:
	if who is Skier:
		return (who as Skier).is_up()
	return (who as Idlers.Person).act == "five"


func _choose_step() -> void:
	match step:
		Step.OFFER:
			var to := (_frame_of().origin - _me) * Vector3(1, 0, 1)
			var way := _velocity_of() - _speed
			way.y = 0.0
			var quick := way.length()
			var when := clampf(-to.dot(way) / maxf(quick * quick, 0.01), 0.0, 9.0)
			var then := (to + way * minf(when, STRIKES)).length()
			if quick > FASTEST * 1.3 or _age > LONGEST or to.length() > 10.0:
				_give_up()
			elif _raised[1] > 0.7 and _raised[0] > 0.5 and then < 1.62 and _slides < 0.5:
				if quick < 1.0 or when < STRIKES:
					_go(Step.STRIKE)
			elif quick > 1.0 and when <= 0.0 and _age > 0.3 and to.length() > 2.0:
				_give_up()
		Step.STRIKE:
			if _time >= STRIKES:
				if _can_reach():
					_go(Step.TOUCH)
				else:
					_give_up()
		Step.TOUCH:
			if _time >= TOUCHES:
				_go(Step.RECOIL)
		Step.RECOIL:
			if _time >= BOUNCES:
				_finish(true)


func _go(next: Step) -> void:
	step = next
	_time = 0.0


func _give_up() -> void:
	_finish(false)


func _finish(is_happy: bool) -> void:
	step = Step.NONE
	gap = INF
	_rest = REST if is_happy else REST * 0.4
	if who is Skier:
		(who as Skier).after_five(is_happy)
	else:
		(who as Idlers.Person).after_five(is_happy)
	who = null


func _velocity_of() -> Vector3:
	return who.velocity if who is Skier else Vector3.ZERO


func _frame_of() -> Transform3D:
	return (who.place as Transform3D).scaled_local(Vector3.ONE * People.SIZE)


# --- Somebody in boots ----------------------------------------------------------------------------


## Turns to the player and takes a step or two, with feet that stay where they are put.
func _come_closer(delta: float) -> void:
	var person := who as Idlers.Person
	var at := person.place.origin
	var to := (_me + _speed * 0.25 - at) * Vector3(1, 0, 1)
	var away := to.length()
	if away > 0.1:
		var facing := atan2(-to.x, -to.z)
		var yaw := person.place.basis.get_euler().y
		person.place.basis = Basis(Vector3.UP, rotate_toward(yaw, facing, 4.5 * delta))
	var want := clampf((away - APART) * 4.0, -0.8, 1.7)
	if absf(away - APART) < 0.12 or away > 4.5:
		want = 0.0
	_slides = move_toward(_slides, want, delta * 7.0)
	if _slides != 0.0 and away > 0.1:
		var next := at + to / away * _slides * delta
		if _land.touching(next, 0.4) == Vector4.ZERO:
			next.y = _land.floor_at(next + Vector3.UP * 0.5)
			person.place.origin = next
	var place := person.place
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ahead := place.basis * Vector3.FORWARD * _slides * 0.22
		var home := place * Vector3(side * 0.15, 0.0, 0.0) + ahead
		home.y = _land.floor_at(home + Vector3.UP * 0.5)
		var goal := Transform3D(place.basis * Basis(Vector3.UP, -side * 0.18), home)
		if _in_air[i] >= 0.0:
			_in_air[i] += delta / LEG
			var t := minf(_in_air[i], 1.0)
			_feet[i] = _from[i].interpolate_with(goal, smoothstep(0.0, 1.0, t))
			_feet[i].origin.y += sin(t * PI) * 0.11
			if t >= 1.0:
				_in_air[i] = -1.0
		elif _in_air[1 - i] < 0.0:
			var off := _feet[i].origin.distance_to(goal.origin)
			if off > 0.13 or _feet[i].basis.z.angle_to(goal.basis.z) > 0.4:
				_from[i] = _feet[i]
				_in_air[i] = 0.0


func _stand(frame: Transform3D) -> void:
	var f := _figure
	f.skis = Figure.Skis.HIDDEN
	f.has_poles = false
	f.knees = [Vector3.ZERO, Vector3.ZERO]
	f.elbows = [Vector3.ZERO, Vector3.ZERO]
	var back := frame.affine_inverse()
	var turned := frame.basis.orthonormalized().transposed()
	for i in 2:
		f.feet[i] = Transform3D(turned * _feet[i].basis, back * _feet[i].origin)
	var middle := (f.feet[0].origin + f.feet[1].origin) * 0.5
	var bounce := sin(_age * 7.0) * 0.012
	f.hips = Transform3D(Basis.IDENTITY, Vector3(middle.x * 0.6, 0.90 + bounce, middle.z * 0.6))
	f.bend = Vector3(0.04, 0.0, 0.0)
	f.look = Basis.IDENTITY
	var free := PackedFloat32Array([maxf(_in_air[0], 0.0), maxf(_in_air[1], 0.0)])
	Stride.settle(f, free)
	f.solve_trunk()
	var from := f.shoulders()
	f.hands = [from * Vector3(-0.27, -0.42, -0.10), from * Vector3(0.27, -0.42, -0.10)]
	f.poles = [Vector3.DOWN, Vector3.DOWN]
	f.solve_limbs()


# --- Both arms ------------------------------------------------------------------------------------


func _draw() -> void:
	var frame := _frame_of()
	if who is Skier:
		var skier := who as Skier
		Moves.pose(skier.moves[0], _figure, skier.rhythm())
	else:
		_stand(frame)
	if _age < 0.3:
		_figure.blend(_old, 1.0 - smoothstep(0.0, 0.3, _age))
	var close := smoothstep(4.0, 2.2, frame.origin.distance_to(_me))
	var mine := smoothstep(0.0, 1.0, _raised[0]) * close
	var theirs := smoothstep(0.0, 1.0, _raised[1])
	var out := (frame.origin - _me) * Vector3(1, 0, 1)
	_lean(_body.figure, _body._frame.global_transform, out, mine)
	_lean(_figure, frame, -out, theirs)
	var spot := _meeting_point()
	var goals: Array[Vector3] = [_ready_spot(0), _ready_spot(1)]
	match step:
		Step.STRIKE:
			# Back a little first, then faster and faster until the hands meet.
			var u := clampf(_time / STRIKES, 0.0, 1.0)
			var much := 2.1 * u * u * u - 1.1 * u * u
			for i in 2:
				goals[i] = goals[i].lerp(spot, much)
			mine = lerpf(mine, 1.0, smoothstep(0.0, 1.0, u))
			theirs = lerpf(theirs, 1.0, smoothstep(0.0, 1.0, u))
		Step.TOUCH:
			goals = [spot, spot]
			mine = 1.0
			theirs = 1.0
		Step.RECOIL:
			var u := clampf(_time / BOUNCES, 0.0, 1.0)
			var much := 1.0 - (1.0 - u) * (1.0 - u) * (1.0 - u)
			for i in 2:
				var springs := Vector3.UP * sin(u * PI) * 0.10
				goals[i] = spot.lerp(goals[i] + springs, much)
	_reach_player(goals[0], out, mine)
	palms[1] = _reach(_figure, frame, _arms[1], goals[1], -out, theirs)
	gap = palms[0].distance_to(palms[1])
	_body.figure.show()
	People.show_live(_figure)


func _reach_player(goal: Vector3, out: Vector3, much: float) -> void:
	palms[0] = _reach(_body.figure, _body._frame.global_transform, _arms[0], goal, out, much)


func _shoulder(i: int) -> Vector3:
	var figure := _body.figure if i == 0 else _figure
	var frame := _body._frame.global_transform if i == 0 else _frame_of()
	var s := Figure.LEFT if _arms[i] == 0 else Figure.RIGHT
	return (
		frame
		* (figure.bones[Figure.CHEST] * (Figure.rest[s + Figure.ARM] - Figure.rest[Figure.CHEST]))
	)


## A hand held up beside the head, a little towards the other one.
func _ready_spot(i: int) -> Vector3:
	var frame := _body._frame.global_transform if i == 0 else _frame_of()
	var ahead := -frame.basis.z.normalized()
	if who:
		ahead = (_frame_of().origin - _me) * Vector3(1, 0, 1)
		ahead = ahead.normalized() * (1.0 if i == 0 else -1.0)
	var side := frame.basis.x.normalized() * (-1.0 if _arms[i] == 0 else 1.0)
	var greets := sin(_age * 9.0) * 0.05 if i == 1 and step == Step.OFFER else 0.0
	return _shoulder(i) + Vector3.UP * 0.50 + ahead * 0.18 + side * (0.10 + greets)


## Between the two shoulders and above them, but not higher than both arms can reach.
func _meeting_point() -> Vector3:
	var a := _shoulder(0)
	var b := _shoulder(1)
	var room := REACH * REACH * 0.95 - (b - a).length_squared() * 0.25
	return (a + b) * 0.5 + Vector3.UP * (clampf(sqrt(maxf(room, 0.0)), 0.0, 0.22) + PALM.z)


func _can_reach() -> bool:
	return _shoulder(0).distance_to(_shoulder(1)) < REACH * 1.94


## The upper body leans and turns towards the other one.
static func _lean(f: Figure, frame: Transform3D, out: Vector3, much: float) -> void:
	var to := (frame.basis.inverse() * out) * Vector3(1, 0, 1)
	if much <= 0.0 or to.length_squared() < 0.0001:
		return
	to = to.normalized()
	var turn := Basis(Vector3.UP.cross(to).normalized(), 0.13 * much)
	turn *= Basis(Vector3.UP, clampf(atan2(-to.x, -to.z), -0.6, 0.6) * 0.5 * much)
	var pivot := f.bones[Figure.SPINE].origin
	var move := Transform3D(turn, pivot - turn * pivot)
	for i in range(Figure.SPINE, Figure.HEAD + 1):
		f.bones[i] = move * f.bones[i]
	for s: int in [Figure.LEFT, Figure.RIGHT]:
		for part: int in [Figure.COLLAR, Figure.ARM, Figure.FOREARM, Figure.HAND, Figure.POLE]:
			f.bones[s + part] = move * f.bones[s + part]
		if f.skis == Figure.Skis.CARRIED:
			f.bones[s + Figure.SKI] = move * f.bones[s + Figure.SKI]
	var yaw := clampf(atan2(-to.x, -to.z), -1.3, 1.3)
	var head := f.bones[Figure.HEAD]
	head.basis = head.basis.orthonormalized().slerp(Basis(Vector3.UP, yaw), much)
	f.bones[Figure.HEAD] = head


## Brings the palm of one hand to a place in the world, fingers up, facing the other one. Returns
## where the palm is then.
static func _reach(
	f: Figure, frame: Transform3D, i: int, goal: Vector3, out: Vector3, much: float
) -> Vector3:
	var s := Figure.LEFT if i == 0 else Figure.RIGHT
	var back := frame.affine_inverse()
	var turned := frame.basis.orthonormalized().transposed()
	var up := turned * Vector3.UP
	var facing := turned * out if out.length_squared() > 0.01 else Vector3.FORWARD
	facing = (facing - up * facing.dot(up)).normalized()
	# Stretched fingers make a fist flatter and longer.
	var across := up.cross(facing) if i == 0 else facing.cross(up)
	var flat := Figure.frame(across, up)
	flat = Basis(flat.x * 0.6, flat.y, flat.z * 1.35) * Figure._fists[i]
	var before := f.bones.slice(s + Figure.COLLAR, s + Figure.HAND + 1)
	var stick := f.bones[s + Figure.POLE]
	var wrist := back * goal - (up * PALM.z + facing * PALM.x) / People.SIZE
	f.hands[i] = before[Figure.HAND].origin.lerp(wrist, much)
	f._solve_arm(i, s)
	var hand := f.bones[s + Figure.HAND]
	var was: Basis = before[Figure.HAND].basis
	hand.basis = Basis(was.x.lerp(flat.x, much), was.y.lerp(flat.y, much), was.z.lerp(flat.z, much))
	f.bones[s + Figure.HAND] = hand
	# A pole dangles from its strap.
	stick.origin = hand.origin + (stick.origin - before[Figure.HAND].origin) * (1.0 - much * 0.6)
	if f.has_poles:
		var hangs := Figure.frame(turned * Vector3.DOWN, facing) * Figure._fists[i]
		stick.basis = stick.basis.orthonormalized().slerp(hangs.orthonormalized(), much)
	f.bones[s + Figure.POLE] = stick
	return frame * (hand.origin + (up * PALM.z + facing * PALM.x) / People.SIZE)
