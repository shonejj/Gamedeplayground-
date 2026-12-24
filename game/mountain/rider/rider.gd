class_name Rider
extends Node3D
## The player: walks and climbs, skis, jumps, flies a paraglider and rides lifts.
## Movement follows the mountain's height data directly instead of using physics bodies, because
## snow needs edge grip, glide and natural take-offs.

signal jumped
signal boarded
signal bumped
signal landed(hard: float)
signal wing_opened
signal wing_closed
## A crash hard enough to be thrown off the feet, with the speed the body is thrown at.
signal fell(push: Vector3)

enum State { WALK, SKI, AIR, GLIDE, WAIT, RIDE, FALL }

const GRAVITY := 13.0
const FOOT := 0.0
const EDGE := 985.0  # the wind turns you back here

const WALK_SPEED := 5.2
const RUN_SPEED := 8.6
const CLIMB_SPEED := 2.4
const JUMP := 7.2
const FASTEST := 34.0
const DRAG := 0.0066  # of the air, on the snow as well as in a jump
const DRAG_TUCKED := 0.0032

const WING_ROOM := 2.6  # height needed to open the paraglider
const GLIDE_SPEED := 14.5
const GLIDE_SINK := 2.1
const DIVE_SPEED := 25.0
const DIVE_SINK := 9.0

const HARD_HIT := 11.0  # metres per second into a tree or rock that knock you over
const FALL_TIME := 1.15

@export var land: Land

var state := State.WALK
var velocity := Vector3.ZERO
## Direction the body points, flat. 0 looks north (-z).
var heading := PI
## Set by the camera, so "up" on the stick means "away from the viewer".
var view_yaw := PI
var combo := Combo.new()
var up := Vector3.UP
var drifting := false
var skid := Vector3.ZERO  # how fast the skis slide sideways over the snow
var tucked := false
var climbing := false
var bank := 0.0  # -1 leaning left, 1 leaning right
var spin := 0.0  # turned so far in this trick
var flip := 0.0
var grabbing := false
var is_pushing := false  # with the poles, on the flat
var height := 0.0  # above the floor
var updraft := 0.0
var lift: Lift
var near_lift: Lift
var visible_position := Vector3.ZERO

var _before := Vector3.ZERO
var _air_time := 0.0
var _trick_time := 0.0
var _hold_time := 0.0
var _near_ground_time := 0.0
var _coyote := 0.0
var _jump_wish := 0.0
var _wing_rest := 0.0
var _downhill_time := 0.0
var _climb_rest := 0.0  # no skis for a moment after climbing
var _bump_rest := 0.0
var _down := 0.0  # seconds left lying in the snow
var _steer := Vector3.ZERO
var _passed := {}
var _boarding := 1.0
var _board_from := Vector3.ZERO


func _ready() -> void:
	combo.banked.connect(func(points: int, chain: int) -> void: Journey.bank(points, chain))


func place(at: Vector3, facing: float) -> void:
	position = at
	position.y = land.floor_at(at + Vector3.UP * 4.0)
	_before = position
	visible_position = position
	velocity = Vector3.ZERO
	heading = facing
	state = State.WALK
	lift = null
	combo.drop()


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func speed() -> float:
	return velocity.length()


func on_snow() -> bool:
	return state == State.SKI or state == State.WALK


func _process(_delta: float) -> void:
	# Movement runs 60 times a second; draw in between those steps on faster screens.
	visible_position = _before.lerp(position, Engine.get_physics_interpolation_fraction())
	if state == State.RIDE and _boarding >= 1.0:
		visible_position = lift.seat().origin


func _physics_process(delta: float) -> void:
	_before = position
	var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_steer = Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, view_yaw)
	tucked = Input.is_action_pressed("tuck")
	_jump_wish = 0.14 if Input.is_action_just_pressed("jump") else _jump_wish - delta
	_wing_rest -= delta
	_bump_rest -= delta
	combo.step(delta)
	match state:
		State.WALK:
			_walk(delta)
		State.SKI:
			_ski(delta)
		State.AIR:
			_fall(delta)
		State.GLIDE:
			_glide(delta)
		State.WAIT:
			_walk_to_stop(delta)
		State.RIDE:
			_ride(delta)
		State.FALL:
			_slide_to_rest(delta)
	if state != State.RIDE:
		_turn_back_at_edge(delta)
		_bump_into_things()
	height = position.y - land.floor_at(position)
	if state == State.SKI or state == State.AIR or state == State.GLIDE:
		_pass_things()


# --- On foot -------------------------------------------------------------------------------------


func _walk(delta: float) -> void:
	var pace := RUN_SPEED if tucked else WALK_SPEED
	var want := _steer * pace
	climbing = false
	var ground := land.normal_at(position.x, position.z, 1.0)
	var deck := land.deck_at(position)
	if _steer.length() > 0.1 and deck == null:
		var dir := _steer.normalized()
		var rise := -(ground.x * dir.x + ground.z * dir.z) / ground.y  # metres up per metre forward
		if rise > 0.0:
			want *= lerpf(1.0, 0.55, clampf(rise / 0.8, 0.0, 1.0))
		if rise > 0.85:
			# Too steep to walk: climb, slowly but surely.
			climbing = true
			_climb_rest = 1.2
			want = dir * CLIMB_SPEED / sqrt(1.0 + rise * rise) * (1.4 if tucked else 1.0)
		# Nobody puts skis on halfway up a rock face.
		var on_rock := land.cover_at(position.x, position.z).r > 0.5
		_climb_rest -= delta
		var skiable := rise < -0.10 and not on_rock and _climb_rest <= 0.0
		_downhill_time = _downhill_time + delta if skiable else 0.0
		if _downhill_time > 0.12:
			_start_skiing(dir)
			return
		heading = rotate_toward(heading, atan2(-dir.x, -dir.z), 11.0 * delta)
	elif deck == null and ground.y < 0.55:
		climbing = true  # hold on to the rock
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(want, (46.0 if _steer.length() > 0.1 else 34.0) * delta)
	velocity = flat
	position += flat * delta
	bank = 0.0
	drifting = false
	_stay_on_floor(delta, 1.2)
	if state == State.WALK:
		_lean(Vector3.UP.lerp(ground, 0.75 if climbing else 0.12), 9.0 * delta)
		if _jump_wish > 0.0:
			_jump(JUMP * 0.85)


func _walk_to_stop(delta: float) -> void:
	velocity = velocity.move_toward(Vector3.ZERO, 30.0 * delta)
	position += velocity * delta
	position.y = land.floor_at(position + Vector3.UP * 0.5)
	if _steer.length() > 0.4 or _jump_wish > 0.0:
		_jump_wish = 0.0
		lift = null
		state = State.WALK


func _start_skiing(dir: Vector3) -> void:
	state = State.SKI
	_downhill_time = 0.0
	heading = atan2(-dir.x, -dir.z)
	velocity = dir * maxf(3.0, velocity.length())


# --- On skis -------------------------------------------------------------------------------------


func _ski(delta: float) -> void:
	var deck := land.deck_at(position)
	var ground := land.normal_at(position.x, position.z) if deck == null else Vector3.UP
	_lean(ground, 12.0 * delta)
	var cover := land.cover_at(position.x, position.z)
	var pull := Vector3.DOWN * GRAVITY
	pull -= ground * pull.dot(ground)
	velocity += pull * delta

	var ahead := forward()
	ahead = (ahead - ground * ahead.dot(ground)).normalized()
	var side := ahead.cross(ground).normalized()
	var fast := velocity.dot(ahead)
	var slip := velocity.dot(side)
	drifting = Input.is_action_pressed("trick") and absf(fast) > 5.0
	var turn := 0.0
	var brake := 0.0
	if _steer.length() > 0.15:
		var goal := atan2(-_steer.x, -_steer.z)
		turn = wrapf(goal - heading, -PI, PI)
		var quick := lerpf(4.2, 1.9, clampf(fast / 26.0, 0.0, 1.0)) * (1.75 if drifting else 1.0)
		if absf(turn) > 2.2 and fast > 2.5:
			brake = 15.0  # pulling back: hockey stop
		heading += clampf(turn, -quick * delta, quick * delta) * _steer.length()
	bank = lerpf(bank, clampf(-turn * 1.4, -1.0, 1.0) * clampf(fast / 14.0, 0.0, 1.0), 7.0 * delta)

	# Edges: sideways speed is turned into forward speed, less so in a drift or on ice.
	var grip := 1.5 if drifting else lerpf(6.5, 1.6, cover.b)
	var kept := slip * exp(-grip * delta)
	# Turning keeps most of the energy; a drift scrubs more of it off.
	var saved := (slip * slip - kept * kept) * (0.55 if drifting else 0.88)
	fast = (1.0 if fast >= 0.0 else -1.0) * sqrt(fast * fast + saved)
	slip = kept
	# Snow and air slow you down.
	var rub := lerpf(0.090, 0.042, cover.g)
	rub = lerpf(rub, 0.015, cover.b)
	var drag := DRAG_TUCKED if tucked else DRAG
	fast = move_toward(
		fast, 0.0, (rub * GRAVITY + brake) * delta + drag * fast * absf(fast) * signf(fast) * delta
	)
	# On the flat, push with the poles.
	is_pushing = (
		_steer.length() > 0.3 and absf(turn) < 1.2 and fast < 7.0 and pull.dot(ahead) > -2.4
	)
	if is_pushing:
		fast += 6.5 * delta
	# Standing still on a slope: edges hold you.
	if _steer.length() < 0.15 and absf(fast) < 0.9 and absf(slip) < 0.9:
		fast = 0.0
		slip = 0.0
	skid = side * slip
	velocity = (ahead * fast + side * slip).limit_length(FASTEST)
	position += velocity * delta

	if drifting and absf(slip) + absf(turn) * 4.0 > 1.4:
		_hold_time += delta
		combo.hold()
		if _hold_time > 0.7:
			_hold_time = -0.9
			combo.add("Powder Drift", 120)
	else:
		_hold_time = minf(_hold_time, 0.0) if drifting else 0.0

	_stay_on_floor(delta, 0.32 + absf(fast) * 0.012)
	if state != State.SKI:
		return
	if _jump_wish > 0.0:
		_jump(JUMP)
		return
	# Slow and wanting to go uphill, or on a deck: carry on by foot.
	var rise := 0.0
	if _steer.length() > 0.3:
		var dir := _steer.normalized()
		rise = -(ground.x * dir.x + ground.z * dir.z) / ground.y
	if speed() < 2.6 and (rise > 0.07 or deck != null):
		state = State.WALK
		drifting = false


func _lean(toward: Vector3, amount: float) -> void:
	up = up.lerp(toward, amount).normalized()


## Follow the floor, or leave it when it drops away faster than gravity.
func _stay_on_floor(delta: float, reach: float) -> void:
	var bridge := land.deck_at(_before)
	if bridge and bridge.is_bridge:
		position = bridge.between_rails(position)
	var bottom := land.floor_at(position)
	var gap := position.y - bottom
	var falls := bottom - land.floor_at(_before)
	var lift_off := gap > reach
	if state == State.SKI and not lift_off:
		# Going over a lip: the floor now falls away faster than before.
		lift_off = velocity.y * delta - falls > 0.055 and gap > 0.05 and speed() > 8.0
	if lift_off:
		_leave_ground()
		return
	if state == State.SKI:
		var ground := (
			land.normal_at(position.x, position.z) if land.deck_at(position) == null else Vector3.UP
		)
		var into := velocity.dot(ground)
		if into < 0.0:
			velocity -= ground * into
	position.y = bottom
	_coyote = 0.12


func _jump(power: float) -> void:
	_jump_wish = 0.0
	velocity.y = maxf(velocity.y, 0.0) + power
	position.y += 0.15
	jumped.emit()
	_leave_ground()


func _leave_ground() -> void:
	state = State.AIR
	_air_time = 0.0
	_trick_time = 0.0
	spin = 0.0
	flip = 0.0
	drifting = false
	climbing = false


# --- In the air ----------------------------------------------------------------------------------


func _fall(delta: float) -> void:
	_air_time += delta
	velocity.y -= GRAVITY * delta
	velocity -= velocity * velocity.length() * (DRAG_TUCKED if tucked else DRAG) * delta
	var trick := Input.is_action_pressed("trick")
	var stick := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	grabbing = false
	if trick:
		_trick_time += delta
		if absf(stick.x) > 0.4:
			spin += signf(stick.x) * 7.6 * delta
		elif absf(stick.y) > 0.4:
			flip += signf(stick.y) * 6.4 * delta
		else:
			grabbing = true
		combo.hold()
	else:
		# Let go and you finish the turn by yourself.
		spin = move_toward(spin, roundf(spin / TAU) * TAU, 9.0 * delta)
		flip = move_toward(flip, roundf(flip / TAU) * TAU, 9.0 * delta)
		if _steer.length() > 0.2:
			velocity += _steer * 5.0 * delta
			heading = rotate_toward(heading, atan2(-_steer.x, -_steer.z), 1.8 * delta)
	position += velocity * delta
	bank = lerpf(bank, 0.0, 4.0 * delta)
	_lean(Vector3.UP, 4.0 * delta)
	if _jump_wish > 0.0 and _wing_rest <= 0.0 and can_open_wing():
		_open_wing()
		return
	if position.y <= land.floor_at(position + Vector3.UP * 0.5):
		_land()


func can_open_wing() -> bool:
	return state == State.AIR and position.y - land.floor_at(position) > WING_ROOM


func _land() -> void:
	position.y = land.floor_at(position + Vector3.UP * 0.5)
	var deck := land.deck_at(position)
	var ground := land.normal_at(position.x, position.z) if deck == null else Vector3.UP
	var hit := -velocity.dot(ground)
	velocity = (velocity + ground * maxf(hit, 0.0)).limit_length(FASTEST)
	var turns := roundi(absf(spin) / TAU * 2.0) * 180
	var flips := roundi(absf(flip) / TAU)
	var off := maxf(absf(wrapf(flip, -PI, PI)), 0.0)
	if off > 1.3:
		# Landed upside down. Snow is soft: you just stop.
		spin = 0.0
		flip = 0.0
		_fall_over(velocity * 0.7)
		return
	if flips > 0:
		combo.add("Backflip" if flips == 1 else "%d Backflips" % flips, 350 * flips)
	if turns >= 360:
		combo.add("%d Spin" % turns, turns)
	if grabbing or (_trick_time > 0.45 and turns < 360 and flips == 0):
		combo.add("Grab", 160)
	if _air_time > 1.1:
		combo.add("Big Air", int(_air_time * 130.0))
	spin = 0.0
	flip = 0.0
	grabbing = false
	landed.emit(hit)
	var is_slow := Vector2(velocity.x, velocity.z).length() < 3.0
	state = State.WALK if deck != null or (is_slow and ground.y > 0.97) else State.SKI
	if state == State.SKI and hit > 17.0:
		velocity *= 0.65


## Thrown off the feet. The body tumbles by itself for a moment, then you get up again.
func _fall_over(push: Vector3) -> void:
	state = State.FALL
	_down = FALL_TIME
	velocity = Vector3(push.x, 0.0, push.z).limit_length(12.0)
	combo.drop()
	bumped.emit()
	fell.emit(push.limit_length(16.0))


func _slide_to_rest(delta: float) -> void:
	_down -= delta
	velocity = velocity.move_toward(Vector3.ZERO, 11.0 * delta)
	position += velocity * delta
	position.y = land.floor_at(position + Vector3.UP * 0.5)
	_lean(Vector3.UP, 6.0 * delta)
	bank = 0.0
	drifting = false
	if _down <= 0.0:
		var flat := (
			land.deck_at(position) != null or land.normal_at(position.x, position.z).y > 0.97
		)
		state = State.WALK if flat else State.SKI


# --- Under the wing ------------------------------------------------------------------------------


func _open_wing() -> void:
	_jump_wish = 0.0
	_wing_rest = 0.35
	state = State.GLIDE
	_hold_time = 0.0
	spin = 0.0
	flip = 0.0
	grabbing = false
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 3.0:
		heading = atan2(-flat.x, -flat.z)
	wing_opened.emit()


func close_wing() -> void:
	_wing_rest = 0.35
	state = State.AIR
	_air_time = 0.0
	_trick_time = 0.0
	wing_closed.emit()


func _glide(delta: float) -> void:
	var turn := 0.0
	var brake := Input.is_action_pressed("trick")
	if _steer.length() > 0.15:
		turn = wrapf(atan2(-_steer.x, -_steer.z) - heading, -PI, PI)
	bank = lerpf(bank, clampf(-turn * 1.3, -1.0, 1.0) * _steer.length(), 3.2 * delta)
	heading += -bank * (1.35 if brake else 1.0) * delta
	var pace := DIVE_SPEED if tucked else GLIDE_SPEED * (0.66 if brake else 1.0)
	var sink := DIVE_SINK if tucked else GLIDE_SINK * (0.8 if brake else 1.0)
	sink += absf(bank) * 1.1
	updraft = _updraft_at(position)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.lerp(forward() * pace, 1.9 * delta)
	velocity = Vector3(flat.x, lerpf(velocity.y, updraft - sink, 2.6 * delta), flat.z)
	position += velocity * delta
	_lean(Vector3.UP, 5.0 * delta)
	var bottom := land.floor_at(position)

	_hold_time += delta
	combo.hold()
	if _hold_time > 3.0:
		_hold_time = -5.0
		combo.add("Air Glide", 150)
	if position.y - bottom < 5.5 and speed() > 11.0:
		_near_ground_time += delta
		if _near_ground_time > 1.0:
			_near_ground_time = -3.0
			combo.add("Low Pass", 220)
	else:
		_near_ground_time = minf(_near_ground_time, 0.0)

	if _jump_wish > 0.0 and _wing_rest <= 0.0:
		_jump_wish = 0.0
		close_wing()
		return
	if position.y <= bottom + 0.1:
		_air_time = 0.0
		_trick_time = 0.0
		wing_closed.emit()
		if speed() > 9.0:
			combo.add("Smooth Landing", 120)
		_land()


## Warm air rising along sunny cliffs, metres per second.
func _updraft_at(at: Vector3) -> float:
	var total := 0.0
	for draft: Array in Land.places.updrafts:
		var away := Vector2(at.x - draft[0], at.z - draft[2]).length()
		if away < draft[3]:
			var top := clampf((float(draft[4]) - at.y) / 30.0, 0.0, 1.0)
			total = maxf(total, 9.5 * top * clampf((float(draft[3]) - away) / 16.0, 0.0, 1.0))
	return total


# --- On a lift -----------------------------------------------------------------------------------


## Called when the player asks to get on. The next car picks them up.
func wait_for(which: Lift) -> void:
	lift = which
	state = State.WAIT


func board(which: Lift) -> void:
	lift = which
	state = State.RIDE
	velocity = Vector3.ZERO
	_boarding = 0.0
	_board_from = position
	combo.finish()
	boarded.emit()


func _ride(delta: float) -> void:
	var seat := lift.seat()
	if _boarding < 1.0:
		_boarding = minf(_boarding + delta * 1.8, 1.0)
		var t := smoothstep(0.0, 1.0, _boarding)
		seat.origin = _board_from.lerp(seat.origin, t) + Vector3.UP * sin(t * PI) * 1.2
	velocity = (seat.origin - position) * Engine.physics_ticks_per_second
	velocity = velocity.limit_length(30.0)
	position = seat.origin
	heading = seat.basis.get_euler().y
	up = Vector3.UP
	bank = 0.0
	lift.hurry = tucked
	if _jump_wish > 0.0:
		_jump_wish = 0.0
		hop_off()


## Leave the car anywhere. In mid-air that means falling, with time to open the wing.
func hop_off() -> void:
	var stop := lift.stop_near(position)
	lift.release()
	lift = null
	if stop != Vector3.INF:
		# Hop onto the platform.
		var time := 0.75
		velocity = (stop - position) / time + Vector3.UP * GRAVITY * time / 2.0
		_leave_ground()
		return
	velocity = velocity * 0.6 + Vector3.UP * 3.0 + forward().cross(Vector3.UP) * 3.5
	_leave_ground()


# --- The world pushes back -----------------------------------------------------------------------


func _turn_back_at_edge(delta: float) -> void:
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var over := absf(position[axis]) - EDGE + 45.0
		if over > 0.0:
			if velocity[axis] * signf(position[axis]) > -6.0:
				velocity[axis] -= signf(position[axis]) * over * 1.3 * delta
			if over > 45.0:
				position[axis] = signf(position[axis]) * EDGE
				velocity[axis] = (
					minf(velocity[axis] * signf(position[axis]), 0.0) * signf(position[axis])
				)


func _bump_into_things() -> void:
	var hit := land.touching(position, 0.55)
	if hit.z <= 0.0:
		return
	var out := Vector3(position.x - hit.x, 0.0, position.z - hit.y).normalized()
	position += out * hit.z
	var into := -velocity.dot(out)
	if into <= 0.0:
		return
	velocity += out * into * 1.25
	if into > HARD_HIT and state != State.GLIDE and state != State.FALL:
		_fall_over(velocity * 0.45 + out * into * 0.2 + Vector3.UP * 1.5)
	elif into > 5.0 and _bump_rest <= 0.0:
		_bump_rest = 0.5
		velocity *= 0.55
		combo.drop()
		bumped.emit()


## Things worth a point when you go past or through them.
func _pass_things() -> void:
	var now := Time.get_ticks_msec()
	if speed() > 12.0 and state == State.SKI:
		var close := land.touching(position, 1.9)
		if close.z > 0.0 and land.touching(position, 0.6).z <= 0.0:
			var key := Vector2(close.x, close.y)
			if now > int(_passed.get(key, 0)):
				_passed[key] = now + 20000
				combo.add("Tree Whisker", 90)
	if state == State.SKI or state == State.AIR:
		for flag: Array in Land.places.slalom:
			if absf(flag[0] - position.x) < 5.0 and absf(flag[2] - position.z) < 5.0:
				if now > int(_passed.get(flag, 0)):
					_passed[flag] = now + 15000
					combo.add("Flag Run", 60)
	if state == State.GLIDE or state == State.AIR:
		for line: Array in Land.places.rings:
			for ring: Array in line:
				var middle := Land.vec(ring)
				if (
					middle.distance_squared_to(position + Vector3.UP * 1.5) < 64.0
					and now > int(_passed.get(ring, 0))
				):
					_passed[ring] = now + 12000
					velocity += forward() * 7.0 + Vector3.UP * 5.5
					combo.add("Ring", 140)
					Sfx.play("ring")
