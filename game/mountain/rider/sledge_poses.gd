class_name SledgePoses
extends RefCounted
## Sitting on a wooden sledge: steering with a foot in the snow on the inside of the turn and by
## leaning over, braking with both heels, paddling on the flat. On foot it follows on its rope.

const SEAT := 0.385  # from the snow up to the hips
const HALF_LONG := 0.46
const HALF_WIDE := 0.17
const ROPE := 2.3  # metres from the hand to the middle of the sledge
const FRONT := Vector3(0.0, 0.25, -0.61)  # where the rope is tied
const REST: Array[Vector3] = [Vector3(-0.155, 0.17, -0.55), Vector3(0.155, 0.17, -0.55)]

var _ride: RidePoses
var _body: RiderBody
var _rider: Rider
var _rope: MeshInstance3D
var _is_tied := false  # to the hand, on foot
var _lies_back := 0.0
var _brake := 0.0
var _paddle := 0.0
var _arms_up := 0.0
var _star := 0.0
var _stretch := 0.0
var _at := Transform3D.IDENTITY  # in the world, while it is pulled or has run away
var _speed := Vector3.ZERO
var _whirl := 0.0


func _init(ride: RidePoses) -> void:
	_ride = ride
	_body = ride.body
	_rider = ride.rider
	_rope = Kit.put(_body._frame, "sledge_rope", "sky")
	_rope.visible = false


func pose(delta: float) -> void:
	var figure := _body.figure
	if _rider.state == Rider.State.RIDE:
		_ride.sit_down(Vector3(0.0, 0.56 + _body._hips.at.y * 0.3, 0.0))
		_ride.goal = Transform3D(
			Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, 0.15),
			figure.hips.origin + Vector3(0.0, 0.10, -0.32)
		)
		for i in 2:
			var out := -1.0 if i == 0 else 1.0
			figure.hands[i] = _ride.goal.origin + Vector3(out * 0.30, 0.25, -0.10)
		figure.solve_limbs()
		return
	_feel(delta)
	var air := _body._air
	var steer := clampf(_body._roll / _rider.gear.lean, -1.0, 1.0) * (1.0 - air)
	var under := Vector3(0.0, 0.90 - SEAT + _body._arms.at.y * 0.4, 0.0)
	_ride.lies = _ride.on_snow(_body._skid, _body._roll * 0.45, HALF_LONG, HALF_WIDE)
	if air > 0.0:
		var nose := 0.10 + 0.05 * sin(_body._time * 2.3)
		_ride.lies = _ride.lies.interpolate_with(
			Transform3D(Basis(Vector3.RIGHT, nose), under), air
		)
	_ride.goal = _ride.lies
	var on := _ride.lies
	# Bumps go through the seat, and in a jump there is air between it and the trousers.
	var up := SEAT + maxf(_body._hips.at.y * 0.55, -0.05) + _ride.jump_on()
	var is_free := _rider.state == Rider.State.AIR
	up += 0.13 * air * float(is_free)
	var hips := on * Vector3(steer * 0.05, up, 0.12 + 0.06 * _lies_back)
	_place_feet(on, steer, up - SEAT)
	if _rider.state == Rider.State.GLIDE:
		_ride.hang_from_lines(hips, 0.0)
		return
	_place_trunk(on, hips, steer)
	_place_hands(on, steer)
	figure.solve_limbs()


func _place_feet(on: Transform3D, steer: float, lifted: float) -> void:
	var figure := _body.figure
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var inside := maxf(steer * out, 0.0)
		var foot := REST[i] + Vector3(0.0, lifted * 0.6, 0.0)
		var pitch := 0.45
		# The inside foot goes down into the snow and turns the sledge.
		var much := smoothstep(0.10, 0.65, inside)
		if _rider.drifting:
			much = maxf(much, smoothstep(0.0, 0.3, inside))
		foot = foot.lerp(Vector3(out * 0.34, 0.035, -0.44), much)
		pitch = lerpf(pitch, 0.30, much)
		foot = foot.lerp(Vector3(out * 0.13, 0.235, -0.76), _lies_back * (1.0 - much))
		pitch = lerpf(pitch, 0.75, _lies_back * (1.0 - much))
		foot = foot.lerp(Vector3(out * 0.27, 0.05, -0.62), _brake)
		pitch = lerpf(pitch, 0.85, _brake)
		if _paddle > 0.01:
			var beat := fposmod(_rider.skiing.stroke + 0.5 * i, 1.0)
			var back := beat < 0.55
			var t := beat / 0.55 if back else (beat - 0.55) / 0.45
			var z := lerpf(-0.62, -0.18, t) if back else lerpf(-0.18, -0.62, t)
			var step := Vector3(out * 0.27, 0.0 if back else sin(t * PI) * 0.13, z)
			foot = foot.lerp(step, _paddle)
			pitch = lerpf(pitch, 0.25 - 0.5 * t if back else 0.25, _paddle)
		foot = foot.lerp(Vector3(out * 0.50, 0.42, -0.55), _star)
		foot = foot.lerp(Vector3(out * 0.12, 0.78, 1.32), _stretch)
		pitch = lerpf(pitch, -1.35, _stretch)
		var turn := Basis(Vector3.UP, -out * (0.12 + 0.35 * much + 0.4 * _star))
		figure.feet[i] = on * Transform3D(turn * Basis(Vector3.RIGHT, pitch), foot)


func _place_trunk(on: Transform3D, hips: Vector3, steer: float) -> void:
	var figure := _body.figure
	var back := 0.10 + 0.42 * _lies_back + 0.22 * _brake
	hips += on.basis * Vector3(0.0, 0.30, 0.42) * _stretch
	var fold := lerpf(back, -1.38, _stretch)
	figure.hips = Transform3D(
		on.basis * Basis(Vector3.BACK, -steer * 0.22) * Basis(Vector3.RIGHT, fold), hips
	)
	var bend := lerpf(0.14 - 0.10 * _lies_back + 0.10 * _paddle, -0.15, _stretch)
	figure.bend = Vector3(
		bend - _body._hips.at.y * 0.9 + sin(_body._time * 1.7) * 0.012,
		-steer * 0.28,
		-steer * 0.40 - _body._arms.at.x * 0.9
	)
	var aside := -steer * 0.45
	if _rider.speed() < 0.6 and _rider.state == Rider.State.SKI:
		aside = sin(_body._time * 0.53) * 0.4 + sin(_body._time * 0.31 + 1.0) * 0.35
	figure.look = Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, 0.05 - 0.12 * _lies_back)
	figure.look = Basis(Vector3.BACK, -steer * 0.20) * figure.look
	figure.solve_trunk()


func _place_hands(on: Transform3D, steer: float) -> void:
	var figure := _body.figure
	var from := figure.shoulders()
	var is_wild := float(_rider.drifting and _rider.state == Rider.State.SKI)
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var inside := smoothstep(0.15, 0.8, steer * out)
		var outside := smoothstep(0.15, 0.8, -steer * out)
		# Holding the rope. In a turn one hand goes behind, the other one up for balance.
		var hand := on * Vector3(out * 0.055, 0.52, -0.16)
		hand = hand.lerp(on * Vector3(out * 0.36, 0.16, 0.34), inside)
		var high := from * Vector3(out * 0.56, 0.02 + 0.28 * is_wild, -0.18)
		hand = hand.lerp(high, outside * (0.55 + 0.45 * is_wild))
		hand = hand.lerp(on * Vector3(out * 0.205, 0.25, 0.16), _lies_back)
		hand = hand.lerp(on * Vector3(out * 0.24, 0.25, 0.24), _brake)
		if _rider.state == Rider.State.AIR:
			var wave := sin(_body._time * 11.0 + i * 1.7) * 0.05
			var up := from * Vector3(out * (0.32 + 0.22 * _star), 0.50 - 0.16 * _star + wave, 0.02)
			hand = hand.lerp(up, _arms_up)
			hand = hand.lerp(on * Vector3(out * 0.18, 0.27, 0.16), _stretch)
		figure.hands[i] = hand + _body._arms.at * 0.5 * (1.0 - _lies_back)
		figure.poles[i] = from.basis * Vector3(0.0, -1.0, -0.3)


# --- On foot -------------------------------------------------------------------------------------


## It slides along behind on its rope. Returns whether it does: while climbing it goes on the back.
func pull(delta: float) -> bool:
	var state := _rider.state
	if _rider.climbing or (state != Rider.State.WALK and state != Rider.State.WAIT):
		_is_tied = false
		return false
	var frame := _body._frame.global_transform
	var hand := frame * _body.figure.hands[1]
	if not _is_tied:
		_is_tied = true
		_at = frame * _ride.shown()
	var off := (_at.origin - hand) * Vector3(1.0, 0.0, 1.0)
	if off.length() > 7.0:  # put somewhere else
		off = _rider.forward() * -ROPE
	if off.length() > ROPE or off.length() < 0.9:
		off = off.normalized() * clampf(off.length(), 0.9, ROPE)
		if off.length() < 0.95 and off.dot(_rider.forward()) > -0.2:
			off = _rider.forward() * -0.95
	var at := _body._on_floor(hand + off)
	var way := (hand - at) * Vector3(1.0, 0.0, 1.0)
	var deck := _rider.land.deck_at(at + Vector3.UP * 0.8)
	var up := Vector3.UP if deck else _rider.land.normal_at(at.x, at.z, 0.8)
	var turn := Basis.looking_at(way - up * way.dot(up), up)
	var now := _at.basis.orthonormalized().slerp(turn, 1.0 - exp(-9.0 * delta))
	at.y = (
		lerpf(_at.origin.y, at.y, 1.0 - exp(-20.0 * delta)) if _at.origin.y - at.y < 3.0 else at.y
	)
	_at = Transform3D(now.scaled(Vector3.ONE * RiderBody.SIZE), at)
	_ride.goal = frame.affine_inverse() * _at
	# The arm is drawn back a little by the weight.
	var figure := _body.figure
	var from := figure.shoulders()
	var moves := clampf(_rider.speed() / 3.0, 0.0, 1.0)
	var held := from * Vector3(0.25, -0.50, 0.10 + 0.12 * moves)
	figure.hands[1] = figure.hands[1].lerp(held, 0.85)
	figure.solve_limbs()
	return true


## Between the hand and the sledge, tight.
func show_rope(is_shown: bool) -> void:
	_rope.visible = is_shown and _is_tied and _rider.gear.kind == Gear.Kind.SLEDGE
	if not _rope.visible:
		return
	var from := _ride.shown() * FRONT
	var to := _body.figure.bones[Figure.RIGHT + Figure.HAND].origin + Vector3(0.0, -0.05, 0.0)
	var line := to - from
	if line.length() < 0.1:
		_rope.visible = false
		return
	var turn := Basis.looking_at(
		line, Vector3.UP if absf(line.normalized().y) < 0.95 else Vector3.BACK
	)
	_rope.transform = Transform3D(turn.scaled_local(Vector3(1.0, 1.0, line.length())), from)


## No longer on foot.
func untie() -> void:
	_is_tied = false


# --- Falling -------------------------------------------------------------------------------------


func let_go() -> void:
	_at = _body._frame.global_transform * _ride.shown()
	var aside := _rider.forward().cross(Vector3.UP) * (3.2 if _rider.bank <= 0.0 else -3.2)
	_speed = _rider.velocity * Vector3(1.1, 0.0, 1.1) + aside
	_whirl = 3.2 if _rider.bank > 0.0 else -3.2


## Without anybody on it, it runs on for a while and turns round.
func run_away(delta: float) -> void:
	_speed = _speed.move_toward(Vector3.ZERO, (2.5 + _speed.length() * 0.9) * delta)
	_whirl = move_toward(_whirl, 0.0, 2.6 * delta)
	var at := _body._on_floor(_at.origin + _speed * delta)
	at.y = maxf(at.y, _at.origin.y - 6.0 * delta)
	var turn := _at.basis.orthonormalized().rotated(Vector3.UP, _whirl * delta)
	var up := _rider.land.normal_at(at.x, at.z, 0.8)
	var ahead := -turn.z
	var flat := Basis.looking_at(ahead - up * ahead.dot(up), up)
	turn = turn.slerp(flat, 1.0 - exp(-6.0 * delta))
	_at = Transform3D(turn.scaled(Vector3.ONE * RiderBody.SIZE), at)
	_ride.goal = _body._frame.global_transform.affine_inverse() * _at


## Its own state now: how far back, how hard on the heels, which show in the air.
func _feel(delta: float) -> void:
	var grab := _rider.tricks.grab if _rider.grabbing else ""
	var on_snow := _rider.state == Rider.State.SKI
	_lies_back = _near(_lies_back, float(_rider.tucked and on_snow), 6.0, delta)
	_brake = _near(_brake, float(_rider.braking and on_snow), 9.0, delta)
	var gear := _rider.gear
	var pushes := on_snow and _rider.is_pushing and _rider.speed() < gear.push_speed
	_paddle = _near(_paddle, float(pushes), 7.0, delta)
	_arms_up = _near(_arms_up, float(grab == "Hands Up" or grab == "Starfish"), 9.0, delta)
	_star = _near(_star, float(grab == "Starfish"), 9.0, delta)
	_stretch = _near(_stretch, float(grab == "Superman"), 7.0, delta)


static func _near(now: float, to: float, quick: float, delta: float) -> float:
	return move_toward(lerpf(now, to, 1.0 - exp(-quick * delta)), to, delta * 0.2)
