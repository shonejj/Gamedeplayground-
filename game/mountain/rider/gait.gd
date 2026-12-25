class_name Gait
extends RefCounted
## How the body moves on foot. Every foot stays exactly where it came down until it is its turn to
## take a step, and hips, back and arms go along (see Stride). Where it gets steep the hands help,
## and on walls Climbing takes over.

const STILL := 0.3  # metres per second: slower than this is standing
const HOME := 0.115  # how far a foot stands from the middle, in the figure's own metres
const SHUFFLE := 0.30  # seconds that a small step on the spot takes
const SINKS := 0.08  # metres a boot goes down into deep snow
const PALM := 0.60  # how far ahead a hand rests on a steep slope, in the figure's own metres
const PALM_STAYS := 0.62  # the part of the time that it stays there

var body: RiderBody
var rider: Rider
var land: Land
var figure: Figure
var climbing: Climbing
var idling := Idling.new()

var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _phase := 0.0
var _late := 0.0  # how far back and arms are behind the feet, which start wherever they stand
var _speed := 0.0  # a little late, so that nothing jumps
var _swings := 0.0  # the same for the arms, which get going later than the legs
var _steep := 0.0
var _moves := false
var _is_new := true
var _was_on_wall := false
var _rests := 1.0  # hands resting on the poles
var _crawl := 0.0  # 0 upright, 1 on hands and feet
var _palms: Array[Palm] = [Palm.new(), Palm.new()]
var _tips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # of the poles, in the world
var _sticks: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]  # which way the poles point, there
var _is_stuck_in: Array[bool] = [false, false]


class Foot:
	var stands: Transform3D  # flat on the ground, in the world; in the air, where it will come down
	var from: Transform3D
	var pitch := 0.0
	var pitch_from := 0.0
	var is_down := true
	var u := 0.0  # 0 just come down, 1 pushing off
	var t := 0.0  # the same in the air


class Palm:
	var at := Vector3.ZERO
	var from := Vector3.ZERO
	var shown := Vector3.ZERO  # where the hand is drawn: it gets there softly
	var is_down := false


func _init(of: RiderBody) -> void:
	body = of
	rider = of.rider
	land = rider.land
	figure = of.figure
	climbing = Climbing.new(of)


## Start again with both feet under the body.
func begin() -> void:
	_is_new = true


func goal() -> Array[float]:
	return RiderBody.STAND


## Where a boot stands right now, or null while it is lifted.
func boot(i: int) -> Variant:
	return _feet[i].stands if _feet[i].is_down and not _was_on_wall else null


## Puts the whole figure into its pose.
func take_pose(delta: float) -> void:
	var on_wall := rider.afoot.ascent.mode != Ascent.Mode.NONE
	if on_wall != _was_on_wall:
		_was_on_wall = on_wall
		_is_new = true
		body.soften(0.30)
		if on_wall:
			climbing.begin()
	elif on_wall and rider.afoot.is_new:
		body.soften(0.30)
		climbing.begin()
	if on_wall:
		rider.afoot.is_new = false
		climbing.take_pose(delta)
		return
	figure.knees = [Vector3.ZERO, Vector3.ZERO]
	figure.elbows = [Vector3.ZERO, Vector3.ZERO]
	var place := body._frame.global_transform
	if _is_new or rider.afoot.is_new:
		_is_new = false
		rider.afoot.is_new = false
		_moves = false
		_speed = 0.0
		for i in 2:
			_feet[i].stands = _print(_home(place, i), place, i)
			_feet[i].is_down = true
			_feet[i].pitch = 0.0
	var velocity := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	_speed = lerpf(_speed, velocity.length(), 1.0 - exp(-11.0 * delta))
	_swings = lerpf(_swings, _speed, 1.0 - exp(-7.0 * delta))
	_late *= exp(-7.0 * delta)
	_steep = lerpf(_steep, rider.afoot.steep, 1.0 - exp(-6.0 * delta))
	_crawl = move_toward(_crawl, 1.0 if rider.climbing else 0.0, delta * 3.5)
	figure.has_poles = _crawl < 0.3 and rider.gear.kind == Gear.Kind.SKIS
	var stands := velocity.length() <= STILL
	if stands:
		_stand(place, delta)
	else:
		_step_out(place, velocity, delta)
	var stamps := idling.step(delta, stands and rider.state == Rider.State.WALK)
	if stamps > 0 and _feet[0].is_down and _feet[1].is_down:
		_lift(_feet[stamps - 1])
	var back := place.affine_inverse()
	var turned := back.basis.orthonormalized()
	var free := PackedFloat32Array([0.0, 0.0])
	for i in 2:
		var foot := _feet[i]
		var at := foot.stands * _rolled(foot.pitch)
		if not foot.is_down:
			at = Stride.swing(
				foot.from,
				foot.pitch_from,
				foot.stands,
				foot.t,
				_speed,
				_more_lift(),
				RiderBody.SIZE
			)
			free[i] = Stride.in_air(foot.t)
		var sole := back * at.origin
		sole.y = minf(sole.y, 0.46)
		figure.feet[i] = Transform3D(turned * at.basis, sole)
	_carry_trunk(place)
	# Nobody sinks lower than that, not even with one foot on a step far above the other.
	var least := figure.hips.origin.y - 0.33
	Stride.settle(figure, free)
	figure.hips.origin.y = maxf(figure.hips.origin.y, least)
	body._look_around(0.0)
	idling.bend(figure)
	figure.solve_trunk()
	for i in 2:
		Stride.set_arm(figure, i, _phase - _late, _swings)
		figure.hands[i] += body._arms.at * 0.35
	_rests = move_toward(_rests, 1.0 - smoothstep(0.3, 1.5, _speed), delta * 5.0)
	if _rests > 0.0:
		_rest_hands()
	idling.place_hands(figure)
	var ways := place.basis.orthonormalized()
	for i in 2:
		_hold_pole(i, place, ways, delta)
		if _crawl > 0.0:
			_support(i, place, back, delta)
		else:
			_palms[i].shown = place * figure.hands[i]
	figure.solve_limbs()


static func _rolled(pitch: float) -> Transform3D:
	var out := Stride.rolled(pitch)
	out.origin *= RiderBody.SIZE
	return out


## Where a foot belongs under the body, before looking at the ground.
func _home(place: Transform3D, i: int) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	return place * Vector3(side * lerpf(HOME, 0.065, Stride.running(_speed)), 0.0, 0.0)


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, rider.afoot.floor_under(at), at.z)


## A boot flat on the ground there, or a little deep in the snow.
func _print(at: Vector3, place: Transform3D, i: int) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	# A boot does not go down over an edge or up a wall by itself.
	var high := place.origin.y
	at.y = clampf(rider.afoot.floor_under(at), high - 0.5, high + 0.5)
	var up := Vector3.UP
	if land.deck_at(at + Vector3.UP * 0.3) == null:
		up = Vector3.UP.slerp(land.normal_at(at.x, at.z, 0.4), 0.9)
		at.y -= rider.afoot.softness * SINKS
	var ahead := (place.basis * Vector3.FORWARD).rotated(
		Vector3.UP, -side * lerpf(0.16, 0.05, clampf(_speed / 4.0, 0.0, 1.0))
	)
	return Transform3D(Basis.looking_at(ahead.slide(up), up), at)


func _more_lift() -> float:
	return rider.afoot.softness * 0.07 + clampf(_steep, 0.0, 0.9) * 0.10


## Walking and running. The clock decides when each foot is on the ground.
func _step_out(place: Transform3D, velocity: Vector3, delta: float) -> void:
	var speed := velocity.length()
	var beat := Stride.rate(_speed, _steep)
	var stays := Stride.share(_speed, beat)
	if not _moves:
		_moves = true
		_choose_first(place, velocity / speed, stays)
	_phase = fposmod(_phase + beat * delta, 1.0)
	var way := velocity / speed
	var facing := clampf(way.dot(-place.basis.z) / RiderBody.SIZE, 0.0, 1.0)
	var ahead := way * minf(speed / beat * stays, 1.45) * Stride.reach(_speed)
	for i in 2:
		var foot := _feet[i]
		var p := fposmod(_phase + 0.5 * i, 1.0)
		var in_air := p >= stays
		if foot.is_down:
			var u := 1.0 if in_air else p / stays
			foot.u = move_toward(foot.u, u, delta * 9.0) if u > foot.u else lerpf(foot.u, u, 0.2)
			var pitch := Stride.roll(foot.u, _speed) * facing
			foot.pitch = move_toward(foot.pitch, pitch, delta * 14.0)
			if (in_air and foot.u > 0.98) or _is_left_behind(place, foot):
				_lift(foot)
		if not foot.is_down:
			var t := (p - stays) / (1.0 - stays) if in_air else 1.0
			var is_new := foot.t == 0.0
			foot.t = minf(maxf(foot.t, t), foot.t + delta * 5.5)
			var left := (1.0 - foot.t) * (1.0 - stays) / beat
			var next := _print(_home(place, i) + velocity * left + ahead, place, i)
			if not is_new:
				# Over an edge the ground is suddenly a metre lower, and the leg must not snap.
				next.origin.y = move_toward(foot.stands.origin.y, next.origin.y, delta * 8.0)
			foot.stands = next
			if foot.t >= 1.0:
				_put_down(foot, Stride.strike(_speed))


## Which foot goes first: the one in the air already, or else the one further behind.
func _choose_first(place: Transform3D, way: Vector3, stays: float) -> void:
	var first := 1
	var p := stays
	if not _feet[0].is_down or not _feet[1].is_down:
		first = 1 if _feet[0].is_down else 0
		p = lerpf(stays, 1.0, _feet[first].t)
	elif (_feet[0].stands.origin - _feet[1].stands.origin).dot(way) < -0.02:
		first = 0
	elif way.dot(place.basis.x) < -0.5:
		first = 0
	var before := _phase
	_phase = fposmod(p - 0.5 * first, 1.0)
	_late = wrapf(_late + _phase - before, -0.5, 0.5)
	for foot in _feet:
		foot.u = 0.45


func _is_left_behind(place: Transform3D, foot: Foot) -> bool:
	var away := foot.stands.origin - place.origin
	return Vector2(away.x, away.z).length() > 1.05


func _lift(foot: Foot) -> void:
	foot.is_down = false
	foot.from = foot.stands
	foot.pitch_from = foot.pitch
	foot.t = 0.0


func _put_down(foot: Foot, pitch: float) -> void:
	foot.is_down = true
	foot.u = 0.0
	foot.pitch = pitch
	body.stepped.emit(foot.stands.origin)


## Standing: feet that are not where they belong step there, one after the other.
func _stand(place: Transform3D, delta: float) -> void:
	_moves = false
	var worst := -1
	var most := 1.0
	for i in 2:
		var foot := _feet[i]
		var home := _print(_home(place, i), place, i)
		if not foot.is_down:
			foot.t = minf(foot.t + delta / SHUFFLE, 1.0)
			foot.stands = home
			most = INF
			if foot.t >= 1.0:
				_put_down(foot, Stride.strike(_speed))
			continue
		foot.pitch = move_toward(foot.pitch, 0.0, delta * 5.0)
		var off := (foot.stands.origin - home.origin) * Vector3(1.0, 0.0, 1.0)
		var turned := foot.stands.basis.z.angle_to(home.basis.z)
		var bad := maxf(off.length() / 0.13, turned / 0.45)
		if bad > most:
			most = bad
			worst = i
	if worst >= 0:
		_lift(_feet[worst])


## Hips and back, with what the speed, a turn or a landing does to them.
func _carry_trunk(place: Transform3D) -> void:
	Stride.set_trunk(figure, _phase - _late, _speed, _steep)
	var shaken := body._hips.at
	var pushed := place.basis.orthonormalized().transposed() * body._shaken
	var into := clampf(-pushed.z, -30.0, 30.0) * smoothstep(0.0, 1.0, _speed + 0.4)
	var lies := clampf(pushed.x * 0.011, -0.22, 0.22)
	var hips := figure.hips
	hips.origin += Vector3(shaken.x + lies * 0.7, shaken.y, shaken.z * 0.6 - into * 0.003)
	hips.basis = Basis(Vector3.BACK, -lies) * Basis(Vector3.RIGHT, -into * 0.004) * hips.basis
	# The weight goes from one leg to the other now and then, and up a steep slope the back bends.
	var rest := 1.0 - smoothstep(0.0, 0.8, _speed)
	var shift := sin(body._time * 0.55) + 0.35 * sin(body._time * 1.31)
	hips.origin += Vector3(shift * 0.028, -absf(shift) * 0.008, 0.0) * rest
	hips.basis = Basis(Vector3.BACK, shift * 0.035 * rest) * hips.basis
	hips.origin += Vector3(0.0, -0.17, 0.06) * _crawl
	hips.basis = hips.basis * Basis(Vector3.RIGHT, -0.22 * _crawl)
	figure.bend += Vector3(0.16 * _crawl, 0.0, -shift * 0.045 * rest)
	figure.hips = hips
	figure.bend += Vector3(into * 0.004 - shaken.y * 0.9, 0.0, -body._arms.at.x * 0.5)
	figure.bend.x += sin(body._time * 1.7) * 0.012


## Standing, the hands rest on the poles.
func _rest_hands() -> void:
	var much := smoothstep(0.0, 1.0, _rests)
	var from := figure.shoulders()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var rests := from * Vector3(side * 0.27, -0.41, -0.15)
		figure.hands[i] = figure.hands[i].lerp(rests, much)
		var elbow := figure.easy_elbow(i, figure.hands[i])
		figure.elbows[i] = figure.elbows[i].normalized().lerp(elbow, much)


## Walking, each pole is set down beside the other foot and stays there until the hand has passed
## it. Running, they just point back.
func _hold_pole(i: int, place: Transform3D, ways: Basis, delta: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var hand := place * figure.hands[i]
	var run := Stride.running(_speed)
	var p := fposmod(_phase + 0.5 * i + 0.5, 1.0)
	var want := Vector3(side * 0.10, -0.62 + 0.25 * run, 0.75)
	var plants := (p < 0.56 or _speed < STILL) and run < 0.6 and idling.busy() < 0.5
	if plants:
		var ahead := 0.10 if _speed > STILL else 0.02
		var spot := hand + ways * Vector3(side * 0.10, 0.0, -ahead)
		if not _is_stuck_in[i] or (_speed < STILL and _tips[i].distance_to(spot) > 1.7):
			_tips[i] = _on_ground(spot)
			if _speed > STILL and not _is_stuck_in[i]:
				body.poled.emit()
		want = ways.transposed() * (_tips[i] - hand)
	elif idling.busy() > 0.0:
		want = Vector3(side * 0.25, -1.0, 0.12)
	_is_stuck_in[i] = plants
	var quick := 1.0 - exp(-(16.0 if plants else 9.0) * delta)
	_sticks[i] = _sticks[i].lerp(want.normalized(), quick).normalized()
	figure.poles[i] = _sticks[i]


## On a steep slope the hands come down in front, each together with the foot of the other side.
func _support(i: int, place: Transform3D, back: Transform3D, delta: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var palm := _palms[i]
	var p := fposmod(_phase + 0.5 * i + 0.5, 1.0)
	var beat := Stride.rate(_speed, _steep)
	var travel := minf(_speed * PALM_STAYS / beat / RiderBody.SIZE, 0.6)
	var next := place * Vector3(side * 0.24, 0.0, -PALM - travel * 0.45)
	next = _on_ground(next)
	var now := palm.at
	if p < PALM_STAYS and _speed > STILL:
		if not palm.is_down:
			palm.is_down = true
			palm.at = next
			body.touched.emit(next, true, false)
	elif _speed > STILL:
		if palm.is_down:
			palm.is_down = false
			palm.from = palm.at
		var t := (p - PALM_STAYS) / (1.0 - PALM_STAYS)
		now = palm.from.lerp(next, smoothstep(0.0, 1.0, t)) + Vector3.UP * sin(t * PI) * 0.22
		palm.at = now
	if now.distance_to(next) > 1.6:
		palm.at = next
		now = next
	palm.shown = palm.shown.lerp(now, 1.0 - exp(-14.0 * delta))
	var fist := back * palm.shown + Vector3(0.0, 0.05, 0.0)
	var much := smoothstep(0.0, 1.0, _crawl)
	figure.hands[i] = figure.hands[i].lerp(fist - figure.fist(i), much)
	figure.elbows[i] = figure.elbows[i].lerp(Vector3(side * 0.7, -0.2, 0.8), much)
	# The fist turns before the arm comes down: in line with the arm it would flip over.
	var turns := smoothstep(0.0, 0.45, _crawl)
	figure.poles[i] = figure.poles[i].slerp(Vector3(side, 0.0, 0.3).normalized(), turns)
