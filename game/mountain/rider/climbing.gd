class_name Climbing
extends RefCounted
## How the body moves on a wall (see Ascent for the movement itself). Hands and feet hold on to
## real places on the rock and let go one after the other: a hand, the opposite foot, the other
## hand, the other foot. Hips stay close to the wall, arms long, and the legs do the pushing.
## In ice and hard snow the hands swing axes and the boots kick their front points in.

## Which limb is which, and when in the round it moves.
enum { HAND_L, HAND_R, FOOT_L, FOOT_R }
const TURNS: Array[float] = [0.0, 0.5, 0.72, 0.22]
## Metres along the wall in one round, slow and in a hurry.
const ROUND := Vector2(0.95, 1.4)
const HOLDS_ON := Vector2(0.71, 0.58)  # the part of a round that a limb stays where it is
## Where hands and feet are at home, in metres from the point the body stands on: right and up.
const HAND_HOME := Vector2(0.30, 2.10)
const FOOT_HOME := Vector2(0.25, 0.54)
## From the fist to the tip of the axe, in the figure's own metres.
const AXE := Vector3(0.0, 0.395, -0.17)
const SHOULDER := 1.86  # metres above the point the body stands on
const ARM := 0.80  # as far as a hand can reach from there, with the chest at the wall
const TOE := Vector3(0.0, 0.0, -0.17)  # from the middle of a sole
const REST_AFTER := 1.6  # seconds without a move

var body: RiderBody
var rider: Rider
var land: Land
var ascent: Ascent
var figure: Figure

var _limbs: Array[Limb] = [Limb.new(), Limb.new(), Limb.new(), Limb.new()]
var _round := 0.0
var _place := Transform3D.IDENTITY  # of the figure, on the wall as it is drawn
var _hips := Vector3.ZERO
## From wrist to fist, a little late: where the hand is changes how it turns, and the other way
## round, and without this the two would never agree.
var _fists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _twist := 0.0
var _hangs := 0.0  # leaning back on straight arms, from 0 to 1
var _look := Vector2.ZERO
var _icy := 0.0
var _still := 0.0
var _was := Ascent.Mode.NONE
var _was_leaping := false
var _gear: Array[MeshInstance3D] = []
var _random := RandomNumberGenerator.new()


class Limb:
	var at := Vector3.ZERO  # where it holds on, in the world
	var from := Vector3.ZERO
	var now := Vector3.ZERO
	var t := 1.0  # on its way: 0 let go, 1 holds on again
	var takes := 0.25  # seconds
	var waits := 0.0

	func holds() -> bool:
		return t >= 1.0

	func let_go(seconds: float, wait := 0.0) -> void:
		from = now
		t = 0.0
		takes = seconds
		waits = wait


func _init(of: RiderBody) -> void:
	body = of
	rider = of.rider
	land = rider.land
	ascent = rider.afoot.ascent
	figure = of.figure


## Hands and feet go from wherever they are to their first holds.
func begin() -> void:
	var place := body._frame.global_transform
	_was = Ascent.Mode.NONE
	_still = 0.0
	_icy = 1.0 if ascent.is_icy else 0.0
	for k in 4:
		var limb := _limbs[k]
		limb.now = place * figure.bones[_bone(k)].origin
		limb.let_go(0.26, 0.05 * TURNS[k] * 4.0)
	_hips = figure.hips.origin
	_twist = 0.0
	_fists = [figure.fist(0), figure.fist(1)]
	_hangs = 0.0


static func _bone(k: int) -> int:
	var s := Figure.LEFT if k % 2 == 0 else Figure.RIGHT
	return s + (Figure.HAND if k < 2 else Figure.FOOT)


func take_pose(delta: float) -> void:
	var mode := ascent.mode
	if mode != _was:
		_was = mode
		if mode == Ascent.Mode.TOP:
			_reach_over()
	_icy = move_toward(_icy, 1.0 if ascent.is_icy else 0.0, delta * 2.0)
	_place = body._frame.global_transform
	if mode == Ascent.Mode.TOP:
		_get_up(delta)
	else:
		_climb(delta)
	_solve(delta)


## The highest hold a hand can reach there: where the wall leans back, that is further down.
## later: metres the body goes up before the hand arrives.
func _hand_hold(spot: Vector2, later: float) -> Vector3:
	var into := -_place.basis.z.normalized()
	var there := _hold(spot)
	for again in 4:
		var deep := (there - _place.origin).dot(into) + 0.15
		var high := spot.y - later - SHOULDER
		if Vector2(deep, high).length() < ARM or spot.y - later < 1.62:
			break
		spot.y -= 0.12
		there = _hold(spot)
	return there


## A hold there on the wall. spot: metres to the right and up.
func _hold(spot: Vector2) -> Vector3:
	var ways := _place.basis.orthonormalized()
	var at := _place.origin + ways.x * spot.x + ways.y * spot.y
	var far := Holds.meet(land, at + ways.z * 1.3, -ways.z, 3.4)
	return at + ways.z * (1.3 - far) if far < INF else at


func _home(k: int) -> Vector2:
	var side := -1.0 if k % 2 == 0 else 1.0
	var home := HAND_HOME if k < 2 else FOOT_HOME
	if k < 2:
		home.y += _icy * 0.06
	return home * Vector2(side, 1.0)


func _climb(delta: float) -> void:
	var creep := ascent.creep
	var pace := creep.length()
	var hurry := smoothstep(Ascent.PACE, Ascent.HURRY, pace)
	var length := lerpf(ROUND.x, ROUND.y, hurry)
	if pace > 0.1:
		length *= lerpf(0.72, 1.0, absf(creep.y) / pace)
	var beat := pace / length
	var stays := lerpf(HOLDS_ON.x, HOLDS_ON.y, hurry)
	var leaps := ascent.leap > 0.0
	if leaps and not _was_leaping:
		_leap()
	_was_leaping = leaps
	_still = 0.0 if pace > 0.12 or leaps else _still + delta
	if not leaps:
		_round = fposmod(_round + beat * delta, 1.0)
	for k in 4:
		var limb := _limbs[k]
		var p := fposmod(_round + TURNS[k], 1.0)
		if limb.holds():
			if leaps:
				continue
			if pace > 0.12 and p > stays and p < 0.95:
				limb.let_go((1.0 - stays) / maxf(beat, 0.6))
			elif pace > 0.12 and _is_folded(k):
				limb.let_go(0.2)
			elif pace <= 0.12 and _still > 0.15 and _is_awkward(k):
				limb.let_go(0.28)
			elif ascent.slip > 0.0:
				# Axes and front points scratch down through the ice.
				limb.at += _place.basis.y.normalized() * creep.y * delta * 0.85
		if not limb.holds():
			_move(k, creep, stays / maxf(beat, 0.5), delta)
		else:
			limb.now = limb.at
	if _still > REST_AFTER:
		_shake_out(delta)


## Climbing down, is this foot already so close to the hips that the leg cannot fold any more? Or
## the hand down at the chest?
func _is_folded(k: int) -> bool:
	var high := (_limbs[k].at - _place.origin).dot(_place.basis.y.normalized())
	return high > 1.0 if k >= 2 else high < 1.5


## Is this hold too far from where the limb is comfortable? Only one lets go at a time.
func _is_awkward(k: int) -> bool:
	for limb in _limbs:
		if not limb.holds():
			return false
	var ways := _place.basis.orthonormalized()
	var away := _limbs[k].at - _place.origin
	return Vector2(away.dot(ways.x), away.dot(ways.y)).distance_to(_home(k)) > 0.46


func _move(k: int, creep: Vector2, stays: float, delta: float) -> void:
	var limb := _limbs[k]
	# In a leap the body is quicker than arms and legs are long: they come along.
	var up := _place.basis.y / RiderBody.SIZE
	var low := (limb.from - _place.origin).dot(up)
	limb.from += up * maxf((1.45 if k < 2 else 0.12) - low, 0.0)
	if limb.waits > 0.0:
		limb.waits -= delta
		limb.now = limb.from
		return
	var before := limb.t
	limb.t = minf(limb.t + delta / limb.takes, 1.0)
	if before == 0.0 or limb.t < 0.7:
		# As far ahead of its home as it will then be left behind.
		var ahead := creep * ((1.0 - limb.t) * limb.takes + stays * 0.5)
		if ascent.leap > 0.0:
			ahead = creep * minf(ascent.leap, (1.0 - limb.t) * limb.takes) * 0.6
		var spot := _home(k) + ahead
		var rough := Vector2(sin(spot.y * 7.0 + k * 2.0), cos(spot.x * 9.0 + k)) * 0.05
		var later := creep.y * (1.0 - limb.t) * limb.takes
		var there := _hand_hold(spot + rough, later) if k < 2 else _hold(spot + rough)
		limb.at = there if before == 0.0 else limb.at.lerp(there, 0.35)
	var out := _place.basis.z / RiderBody.SIZE
	var t := limb.t
	if k < 2 and _icy > 0.5:
		# Pull the pick out, swing back, and hit.
		var hit := t * t * (2.2 - 1.2 * t)
		var arc := sin(t * PI) * (1.0 - t * 0.35)
		limb.now = limb.from.lerp(limb.at, hit) + out * arc * 0.55 + up * arc * 0.22
	else:
		var kick := 0.34 if _icy > 0.5 else 0.17
		kick = 0.08 if k < 2 else kick  # hands stay close, the shoulder is not far behind them
		limb.now = limb.from.lerp(limb.at, smoothstep(0.0, 1.0, t))
		limb.now += out * sin(t * PI) * kick
	if limb.holds():
		limb.now = limb.at
		_strike(k)


func _strike(k: int) -> void:
	var limb := _limbs[k]
	body.touched.emit(limb.at, k < 2, _icy > 0.5)


## All four let go: the feet push last, the hands catch first.
func _leap() -> void:
	var way := ascent.creep.normalized() if ascent.creep.length() > 0.1 else Vector2.UP * -1.0
	for k in 4:
		var limb := _limbs[k]
		var takes := Ascent.LEAP_TIME * (0.78 if k < 2 else 0.72)
		limb.let_go(takes, 0.02 + 0.04 * (k % 2) if k < 2 else 0.12 + 0.05 * (k % 2))
	_round = 0.05 if way.x <= 0.0 else 0.55


## Nobody asks for anything: hang on long arms, give one of them a rest and look about.
func _shake_out(_delta: float) -> void:
	var time := _still - REST_AFTER
	var turn := fposmod(time, 6.4)
	var k := HAND_R if int(time / 6.4) % 2 == 0 else HAND_L
	var limb := _limbs[k]
	if turn < 3.0:
		var side := -1.0 if k == HAND_L else 1.0
		var much := smoothstep(0.0, 0.5, turn)
		var shake := sin(time * 21.0) * 0.05 * smoothstep(0.6, 0.9, turn)
		shake *= 1.0 - smoothstep(2.0, 2.4, turn)
		var hangs := _place * Vector3(side * 0.44, 0.78 + shake, 0.36 + shake * 0.6)
		limb.t = 1.0
		limb.now = limb.at.lerp(hangs, much)
	elif limb.now != limb.at and limb.holds():
		limb.let_go(0.35)


## Hands onto the edge, then one foot after the other.
func _reach_over() -> void:
	var flat := Transform3D(Basis.looking_at(ascent.into, Vector3.UP), ascent.brink)
	for k in 4:
		var limb := _limbs[k]
		var side := -1.0 if k % 2 == 0 else 1.0
		var spot := flat * Vector3(side * (0.36 if k < 2 else 0.17), 0.0, 0.34 if k < 2 else 0.05)
		var far := Holds.meet(land, spot + Vector3.UP * 0.7, Vector3.DOWN, 1.6)
		spot.y += 0.7 - far if far < INF else 0.0
		limb.at = spot
		var time := ascent._rise_time
		if k < 2:
			limb.let_go(0.24, 0.10 * k)
		else:
			limb.let_go(time * 0.34, time * (0.22 if k == FOOT_R else 0.52))


func _get_up(delta: float) -> void:
	for k in 4:
		var limb := _limbs[k]
		if limb.waits > 0.0:
			limb.waits -= delta
			continue
		if not limb.holds():
			limb.t = minf(limb.t + delta / limb.takes, 1.0)
			var t := limb.t
			limb.now = limb.from.lerp(limb.at, smoothstep(0.0, 1.0, t))
			limb.now += (Vector3.UP * 0.35 - ascent.into * 0.2) * sin(t * PI)
			if limb.holds():
				_strike(k)
	# In the end the hands push off and come along.
	var off := smoothstep(0.66, 1.0, ascent.rises)
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		if off > 0.0:
			var hangs := _place * Vector3(side * 0.30, 0.86, -0.16)
			_limbs[k].now = _limbs[k].at.lerp(hangs, off)


## From four places on the wall to a whole body.
func _solve(delta: float) -> void:
	var back := _place.affine_inverse()
	var stands := smoothstep(0.15, 0.95, ascent.rises) if ascent.mode == Ascent.Mode.TOP else 0.0
	var free := PackedFloat32Array([0.0, 0.0])
	var middle := 0.0
	var reach := 0.0
	var near := 0.0
	figure.has_poles = false
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_place_foot(i, back * _limbs[2 + i].now, stands)
		free[i] = 0.0 if _limbs[2 + i].holds() else sin(_limbs[2 + i].t * PI)
		middle += figure.feet[i].origin.x * (1.0 - free[i] * 0.8) * 0.5
		if not _limbs[i].holds():
			reach += side * sin(_limbs[i].t * PI)
		near += (back * _limbs[i].at).z * 0.5
	# Hips at the wall and shoulders away from it: straight arms do not get tired. For the next
	# hold the chest comes close, which makes the reach longer.
	var is_rock := (1.0 - _icy) * (1.0 - stands)
	_hangs = lerpf(_hangs, is_rock * (1.0 - absf(reach)), 1.0 - exp(-8.0 * delta))
	var quick := 1.0 - exp(-13.0 * delta)
	var goal := Vector3(middle * 0.55, 1.08, lerpf(0.26, 0.34, _icy))
	if _still > REST_AFTER:
		goal += Vector3(0.0, -0.07, 0.07)
	if ascent.mode == Ascent.Mode.TOP:
		goal = Vector3(0.0, lerpf(0.80, 0.93, stands), lerpf(0.32, 0.0, stands))
	else:
		# Where the rock bulges the body keeps its distance, and it leans in where the wall leans back.
		goal.z += clampf(near + 0.12, -0.36, 0.0) * 0.55
		goal.z += clampf(near, 0.0, 0.55) * 0.92
	goal.y += clampf(body._hips.at.y * 0.5, -0.08, 0.05)
	_hips = _hips.lerp(goal, quick)
	_twist = lerpf(_twist, reach, 1.0 - exp(-10.0 * delta))
	var folds := sin(clampf(ascent.rises, 0.0, 1.0) * PI) if ascent.mode == Ascent.Mode.TOP else 0.0
	figure.hips = Transform3D(
		(
			Basis(Vector3.UP, _twist * 0.18)
			* Basis(Vector3.BACK, _twist * 0.06)
			* Basis(Vector3.RIGHT, (0.10 + _hangs * 0.22) * (1.0 - stands) - folds * 0.55)
		),
		_hips
	)
	figure.bend = Vector3(0.02 + folds * 0.75 - _hangs * 0.06, _twist * -0.10, _twist * 0.06)
	Stride.settle(figure, free)
	figure.hips.origin.y = maxf(figure.hips.origin.y, _hips.y - 0.10)
	_look_about(delta, stands)
	figure.solve_trunk()
	for i in 2:
		_fists[i] = _fists[i].lerp(figure.fist(i), 0.3)
	_pull_up(back)
	for i in 2:
		_bend_knee(i, stands)
		_place_hand(i, back * _limbs[i].now, stands)
	figure.solve_limbs()


## Arms are only so long: the hips follow when a hold is further away than that.
func _pull_up(back: Transform3D) -> void:
	var pull := Vector3.ZERO
	for again in 2:
		var more := Vector3.ZERO
		for i in 2:
			var limb := _limbs[i]
			var hand := _wrist(i, back * limb.now)
			var to := hand - figure.shoulder(i, hand)
			var over := clampf(to.length() - 0.478, 0.0, 0.30)
			more += to.normalized() * over * smoothstep(0.4, 1.0, limb.t)
		if more != Vector3.ZERO:
			pull = (pull + more).limit_length(0.16)
			figure.hips.origin = _hips + pull
			figure.solve_trunk()


## Where the wrist has to be for a hand that holds on there. swing: how far an axe leans back.
func _wrist(i: int, hold: Vector3, swing := 0.0) -> Vector3:
	var fist := hold + Vector3(0.0, -0.01, 0.045)
	fist = fist.lerp(hold - Basis(Vector3.RIGHT, swing) * AXE, smoothstep(0.2, 0.8, _icy))
	return fist - _fists[i]


func _place_foot(i: int, hold: Vector3, stands: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	# On rock the feet turn out and stand on their inner edge. Front points go straight in.
	var turned := side * lerpf(-0.55, -0.12, _icy)
	var tips := lerpf(-0.10, 0.10, _icy) + (PI * 0.5 - ascent.angle) * 0.7
	var limb := _limbs[2 + i]
	if not limb.holds():
		tips -= sin(limb.t * PI) * lerpf(0.25, 0.7, _icy)
	var turn := Basis(Vector3.UP, turned) * Basis(Vector3.RIGHT, tips * (1.0 - stands))
	var sole := hold - turn * TOE * (1.0 - stands)
	if not limb.holds():
		sole.y = minf(sole.y, _hips.y - 0.32)  # no leg folds up further than that
	figure.feet[i] = Transform3D(turn, sole)


## On rock the knees go out to the side, so that the hips can stay close to the wall.
func _bend_knee(i: int, stands: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var s := Figure.LEFT if i == 0 else Figure.RIGHT
	var joint := figure.hips * (Figure.rest[s + Figure.THIGH] - Figure.rest[Figure.HIPS])
	var line := (figure.feet[i] * Vector3(0.0, 0.10, 0.0) - joint).normalized()
	var never := Vector3(-0.3 * side, 0.6, 0.742)
	var usual := Vector3(0.456 * side, 0.588, -0.292).lerp(Vector3(0.19 * side, 0.62, -0.426), _icy)
	var knee := Figure.easy_bend(line, never, usual).normalized()
	figure.knees[i] = knee.lerp(Vector3(side * 0.2, 0.0, -1.0), stands)


func _place_hand(i: int, hold: Vector3, stands: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var limb := _limbs[i]
	var axe := smoothstep(0.2, 0.8, _icy)
	var swing := 0.0 if limb.holds() else sin(limb.t * PI) * (1.1 - 0.4 * limb.t) * axe
	var hand := _wrist(i, hold, swing)
	# On its way up past the shoulder a hand goes round it.
	var from := figure.shoulder(i, hand)
	var near := 0.26 - hand.distance_to(from)
	hand.z -= maxf(near, 0.0) * 2.0 * (1.0 - stands) * sin(limb.t * PI) * (1.0 - axe)
	# In front of the chest, but where the rock leans over it reaches straight up beside the head.
	var room := lerpf(0.20, 0.10, axe) * (1.0 - smoothstep(0.0, 0.55, hand.y - from.y))
	hand.z = minf(hand.z, lerpf(from.z - room, hand.z, stands))
	figure.hands[i] = hand
	figure.elbows[i] = figure.easy_elbow(i, hand)
	var flat := Vector3(side, -0.15, 0.25).lerp(Vector3(side * 0.3, 0.0, 1.0), stands)
	figure.poles[i] = flat.normalized().lerp(Basis(Vector3.RIGHT, swing) * Vector3.DOWN, axe)


## Up to the next hold, down past the feet, or along the wall.
func _look_about(delta: float, stands: float) -> void:
	var creep := ascent.creep / Ascent.PACE
	var want := Vector2(-creep.x * 0.7 - _twist * 0.18, 0.30 + 0.12 * creep.y)
	if creep.y < -0.2:
		want = Vector2(0.55 if fposmod(body._time, 4.0) < 2.0 else -0.55, -0.55)
	elif _still > REST_AFTER:
		var time := _still - REST_AFTER
		want = Vector2(0.75 * sin(time * 0.9), -0.30 + 0.35 * sin(time * 0.55 + 1.0))
	want = want.lerp(Vector2.ZERO, stands)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * delta))
	figure.look = Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)


## Axes and crampons in ice, a bag of chalk on rock.
func show_gear(on_wall: bool) -> void:
	if _gear.is_empty():
		if not on_wall:
			return
		for id: String in ["ice_axe", "ice_axe", "crampon", "crampon", "chalk_bag"]:
			_gear.append(Kit.put(body._frame, id, "sky"))
	var icy := on_wall and ascent.is_icy
	for i in 5:
		_gear[i].visible = icy if i < 4 else on_wall and not icy
	if not on_wall:
		return
	for i in 2:
		var up := -figure.poles[i].normalized()
		var back := (Vector3.BACK - up * up.z).normalized()
		var s := Figure.LEFT if i == 0 else Figure.RIGHT
		var fist := figure.bones[s + Figure.POLE].origin
		_gear[i].transform = Transform3D(Basis(up.cross(back), up, back), fist)
		_gear[2 + i].transform = figure.sole(i)
	_gear[4].transform = (
		figure.bones[Figure.HIPS] * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.11))
	)
