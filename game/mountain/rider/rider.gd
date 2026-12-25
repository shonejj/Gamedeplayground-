class_name Rider
extends Node3D
## The player: walks and climbs, skis, skates, jumps, flies a paraglider and rides lifts.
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

enum State { WALK, SKI, AIR, GLIDE, WAIT, RIDE, FALL, SKATE, PASTIME }

const GRAVITY := 13.0
const EDGE := 985.0  # the wind turns you back here

const WALK_SPEED := 5.4
const RUN_SPEED := 8.6
const CLIMB_SPEED := 5.0  # along the slope
const JUMP := 7.2

const FASTEST := 34.0
const DRAG := 0.0092  # of the air, on the snow as well as in a jump
const DRAG_TUCKED := 0.0042
const CARVE := 29.0  # metres per second squared: how hard the edges can turn you
const CARVE_DRIFT := 46.0
const TURN_FASTEST := 3.8  # radians per second, when slow
const SKATE_SPEED := 8.5  # pushing with the poles

const SKATES_ON := 11.0  # slower than this on the ice, skis make way for skates
const HOP := 5.5  # skating into a bank of snow faster than this takes you over it
const TURN_NAMES := {360: "Toe Loop", 540: "Axel", 720: "Double Loop", 900: "Double Axel"}

const WING_ROOM := 1.7  # height needed to open the paraglider
const HOLD_TO_FLY := 0.32  # seconds the jump button is held for the wing to open by itself

const HARD_HIT := 13.0  # metres per second into something hard that knock you over
const SOFT_HIT := 7.0  # and into another person
const FALL_TIME := 1.05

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
var braking := false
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
var flight := Flight.new()
var skating := Skating.new()
var on_skates := false  # on the ice, and in a jump from there
var feats: Feats
var pastime := Pastime.new()  # sitting down, petting the dog and so on

## Where everything is drawn: between two movement steps, so fast screens see even movement.
var visible_position := Vector3.ZERO
var visible_heading := PI
var visible_up := Vector3.UP

var _before := Vector3.ZERO
var _heading_before := PI
var _up_before := Vector3.UP
var _soft := 0.0  # metres the picture still lags behind after a step up or down
var _soft_before := 0.0
var _twist := 0.0  # radians the picture still has to turn after facing another way at once
var _twist_before := 0.0

var _stick := Vector2.ZERO
var _steer := Vector3.ZERO  # the stick, turned to where the camera looks
var _turning := 0.0  # radians per second, on skis
var _walked := 0.0  # seconds
var _air_time := 0.0
var _trick_time := 0.0
var _hold_time := 0.0
var _near_ground_time := 0.0
var _jump_wish := 0.0
var _jump_held := 0.0
var _has_jumped := false
var _wing_rest := 0.0
var _downhill_time := 0.0
var _climb_rest := 0.0  # no skis for a moment after climbing
var _bump_rest := 0.0
var _squeeze := 0.0  # seconds left in which trees let you through
var _stuck_time := 0.0
var _stuck_at := Vector3.ZERO
var _down := 0.0  # seconds left lying in the snow
var _whirl := Vector2.ZERO  # turns and flips asked for by a swipe, in radians
var _boarding := 1.0
var _board_from := Vector3.ZERO
var _path: Array[Vector3] = []  # the way to the car
var _let_go := false  # of the stick, since asking for a lift
var _leaned := 0.0  # seconds spent pushing against a bank of snow


func _ready() -> void:
	combo.banked.connect(func(points: int, chain: int) -> void: Journey.bank(points, chain))
	feats = Feats.new(self)


func place(at: Vector3, facing: float) -> void:
	position = at
	position.y = land.floor_at(at + Vector3.UP * 4.0)
	velocity = Vector3.ZERO
	heading = facing
	up = Vector3.UP
	state = State.WALK
	lift = null
	_turning = 0.0
	_squeeze = 0.0
	bank = 0.0
	_path.clear()
	combo.drop()
	cut()


## Show the rider where they are now, without moving there from the last place.
func cut() -> void:
	_before = position
	_heading_before = heading
	_up_before = up
	_soft = 0.0
	_soft_before = 0.0
	_twist = 0.0
	_twist_before = 0.0
	visible_position = position
	visible_heading = heading
	visible_up = up


## Face this way from now on. The body swings around to it, however far that is.
func _face(way: Vector3) -> void:
	var from := heading
	heading = atan2(-way.x, -way.z)
	var by := wrapf(from - heading, -PI, PI)
	_twist = wrapf(_twist + by, -PI, PI)
	_twist_before = wrapf(_twist_before + by, -PI, PI)
	_heading_before = heading


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func speed() -> float:
	return velocity.length()


func on_snow() -> bool:
	return state == State.SKI or state == State.WALK or state == State.SKATE


func _process(_delta: float) -> void:
	# Movement runs 60 times a second; draw in between those steps on every screen.
	var t := Engine.get_physics_interpolation_fraction()
	visible_position = _before.lerp(position, t)
	visible_position.y += lerpf(_soft_before, _soft, t)
	visible_heading = lerp_angle(_heading_before, heading, t) + lerpf(_twist_before, _twist, t)
	visible_up = _up_before.lerp(up, t).normalized()
	if state == State.RIDE and _boarding >= 1.0:
		visible_position = lift.seat().origin


func _physics_process(delta: float) -> void:
	_before = position
	_heading_before = heading
	_up_before = up
	_soft_before = _soft
	_soft *= exp(-11.0 * delta)
	_twist_before = _twist
	_twist *= exp(-8.0 * delta)
	_stick = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_steer = Vector3(_stick.x, 0.0, _stick.y).rotated(Vector3.UP, view_yaw)
	tucked = Input.is_action_pressed("tuck")
	_jump_wish = 0.16 if Input.is_action_just_pressed("jump") else _jump_wish - delta
	_jump_held = _jump_held + delta if Input.is_action_pressed("jump") else 0.0
	_wing_rest -= delta
	_bump_rest -= delta
	_squeeze -= delta
	braking = false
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
			_go_to_car(delta)
		State.RIDE:
			_ride(delta)
		State.FALL:
			_slide_to_rest(delta)
		State.SKATE:
			_skate(delta)
		State.PASTIME:
			_enjoy(delta)
	on_skates = state == State.SKATE or (on_skates and state == State.AIR)
	if state not in [State.RIDE, State.WAIT, State.PASTIME]:
		_turn_back_at_edge(delta)
		_keep_out_of_stations()
		if _squeeze <= 0.0:
			_bump_into_things()
		_notice_being_stuck(delta)
	height = position.y - land.floor_at(position)
	if state == State.SKI or state == State.AIR or state == State.GLIDE:
		feats.notice()


# --- On foot -------------------------------------------------------------------------------------


func _walk(delta: float) -> void:
	var push := _steer.length()
	_walked = _walked + delta if push > 0.7 and not climbing else 0.0
	# Whoever keeps walking starts to run; the tuck button runs at once.
	var pace := RUN_SPEED if tucked else lerpf(WALK_SPEED, RUN_SPEED, smoothstep(0.7, 2.2, _walked))
	var want := _steer * pace
	climbing = false
	var form := land.round_at(position.x, position.z)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized()
	var deck := land.deck_at(position)
	if push > 0.1 and deck == null and land.is_ice(position):
		_start_skating()
		return
	if push > 0.1 and deck == null:
		var dir := _steer / push
		var rise := form.y * dir.x + form.z * dir.z  # metres up per metre forward
		if rise > 0.0:
			want *= lerpf(1.0, 0.62, clampf(rise / 0.8, 0.0, 1.0))
		if rise > 0.85:
			# Too steep to walk: use the hands.
			climbing = true
			_climb_rest = 0.5
			want = dir * push * CLIMB_SPEED / sqrt(1.0 + rise * rise) * (1.35 if tucked else 1.0)
		_climb_rest -= delta
		var skiable := rise < -0.10 and _climb_rest <= 0.0
		_downhill_time = _downhill_time + delta if skiable else 0.0
		if _downhill_time > 0.12:
			_start_skiing(dir)
			return
	elif deck == null and ground.y < 0.55:
		climbing = true  # hold on to the rock
	if push > 0.1:
		var off := wrapf(atan2(-_steer.x, -_steer.z) - heading, -PI, PI)
		heading += off * (1.0 - exp(-12.0 * delta))
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.lerp(want, 1.0 - exp(-(11.0 if push > 0.1 else 13.0) * delta))
	if push <= 0.1 and flat.length() < 0.15:
		flat = Vector3.ZERO
	velocity = flat
	position += flat * delta
	bank = 0.0
	drifting = false
	_stay_between_rails()
	if _takes_off():
		_leave_ground()
		return
	_stand_on(land.floor_at(position))
	_lean(Vector3.UP.lerp(ground, 0.75 if climbing else 0.12), 9.0, delta)
	if _jump_wish > 0.0:
		_jump(JUMP * 0.85)


func _start_skiing(dir: Vector3) -> void:
	state = State.SKI
	_downhill_time = 0.0
	_turning = 0.0
	_face(dir)
	velocity = dir * maxf(3.0, velocity.length())


## Puts the feet on the floor. A step up or down is drawn as a quick movement, not as a jump.
func _stand_on(bottom: float) -> void:
	var step := bottom - position.y
	var usual := 0.10 + velocity.length() * 0.03
	if absf(step) > usual and absf(step) < 3.6:
		_soft -= step - signf(step) * usual
	position.y = bottom


# --- On skis -------------------------------------------------------------------------------------


func _ski(delta: float) -> void:
	var deck := land.deck_at(position)
	var form := land.round_at(position.x, position.z)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized() if deck == null else Vector3.UP
	_lean(ground, 12.0, delta)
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
	var off := _choose_turn(fast, pull, delta)
	heading += _turning * delta
	# Lean as far as the turn needs.
	var lies := clampf(-_turning * maxf(fast, 0.0) / CARVE * 1.15, -1.0, 1.0)
	bank = lerpf(bank, lies, 1.0 - exp(-9.0 * delta))

	# Edges: sideways speed is turned into forward speed, less so in a drift or on ice.
	var grip := 1.5 if drifting else lerpf(6.5, 1.8, cover.b)
	var kept := slip * exp(-grip * delta)
	# Turning keeps most of the energy; a drift scrubs more of it off.
	var saved := (slip * slip - kept * kept) * (0.60 if drifting else 0.90)
	fast = (1.0 if fast >= 0.0 else -1.0) * sqrt(fast * fast + saved)
	slip = kept
	# Snow and air slow you down, stone much more.
	var rub := lerpf(0.085, 0.040, cover.g)
	rub = lerpf(lerpf(rub, 0.22, cover.r), 0.015, cover.b)
	var drag := DRAG_TUCKED if tucked else DRAG
	fast = move_toward(
		fast, 0.0, (rub * GRAVITY + 15.0 * float(braking) + drag * fast * fast) * delta
	)
	# On the flat, push with the poles.
	var push := _steer.length()
	var uphill := -pull.dot(ahead) / GRAVITY
	is_pushing = push > 0.3 and absf(off) < 1.2 and fast < SKATE_SPEED and uphill > -0.08
	if is_pushing and uphill < 0.13:
		fast += 7.5 * push * (1.0 - fast / SKATE_SPEED * 0.6) * delta + uphill * GRAVITY * delta
	# Standing still on a slope: edges hold you.
	if push < 0.15 and absf(fast) < 0.9 and absf(slip) < 0.9:
		fast = 0.0
		slip = 0.0
	skid = side * slip
	velocity = (ahead * fast + side * slip).limit_length(FASTEST)
	position += velocity * delta
	_count_drift(slip, off, delta)

	_stay_between_rails()
	if _takes_off():
		_leave_ground()
		return
	_ride_the_snow()
	if _jump_wish > 0.0:
		_jump(JUMP)
		return
	if deck == null and speed() < SKATES_ON and land.is_ice(position):
		_start_skating()
		return
	# Slow and wanting to go uphill, or on a deck: carry on by foot.
	var rise := 0.0
	if push > 0.3:
		rise = (form.y * _steer.x + form.z * _steer.z) / push
	if speed() < 2.6 and (rise > 0.09 or deck != null):
		state = State.WALK
		drifting = false


## How the skis turn, eased so that they draw curves and never corners. Returns how far the skier
## wants to turn altogether.
func _choose_turn(fast: float, pull: Vector3, delta: float) -> float:
	var push := _steer.length()
	var off := 0.0
	var want := 0.0
	var most := minf(TURN_FASTEST, (CARVE_DRIFT if drifting else CARVE) / maxf(absf(fast), 1.0))
	if push > 0.15:
		off = wrapf(atan2(-_steer.x, -_steer.z) - heading, -PI, PI)
		want = clampf(off * 3.4, -most, most) * minf(push * 1.15, 1.0)
		braking = absf(off) > 2.2 and fast > 2.5  # pulling back: hockey stop
	elif fast > 4.0 and pull.length() > 1.0:
		# Hands off: the skis find their own way down.
		off = wrapf(atan2(-pull.x, -pull.z) - heading, -PI, PI)
		want = clampf(off * 0.6, -0.5, 0.5) if absf(off) < 2.0 else 0.0
	if fast > 6.0 and absf(off) < 1.3:
		want = clampf(want + _look_out() * most, -most, most)
	_turning = lerpf(_turning, want, 1.0 - exp(-(11.0 if drifting else 8.5) * delta))
	return off if push > 0.15 else 0.0


## A tree straight ahead? Then the skis turn a little aside, -1 to the right, 1 to the left.
func _look_out() -> float:
	var way := velocity.normalized()
	for t: float in [0.28, 0.55]:
		var at := position + velocity * t
		var thing := land.touching(at, 1.5)
		if thing.z > 0.0:
			var to := Vector3(thing.x - position.x, 0.0, thing.y - position.z)
			var aside := way.cross(to).y  # positive when it stands to the left
			return (-0.55 if aside > 0.0 else 0.55) * (1.0 - t * 0.7)
	return 0.0


func _count_drift(slip: float, off: float, delta: float) -> void:
	if drifting and absf(slip) + absf(off) * 4.0 > 1.4:
		_hold_time += delta
		combo.hold()
		if _hold_time > 0.7:
			_hold_time = -0.9
			combo.add("Powder Drift", 120)
	else:
		_hold_time = minf(_hold_time, 0.0) if drifting else 0.0


func _lean(toward: Vector3, quick: float, delta: float) -> void:
	up = up.lerp(toward, 1.0 - exp(-quick * delta)).normalized()


## Follow the snow like legs do that bend over every bump, without losing speed.
func _ride_the_snow() -> void:
	var before := velocity.length()
	var bottom := land.floor_at(position)
	var ground := Vector3.UP
	if land.deck_at(position) == null:
		var form := land.round_at(position.x, position.z)
		bottom = form.x
		ground = Vector3(-form.y, 1.0, -form.z).normalized()
	velocity = velocity.slide(ground).normalized() * before
	_stand_on(bottom + land.bank_at(position))


## Whether the ground drops away enough to fly for real. Little ripples do not count.
func _takes_off() -> bool:
	if Vector2(velocity.x, velocity.z).length() < 2.0:
		return false
	if state == State.WALK:
		# Over an edge, not just down a slope.
		var next := position + velocity * 0.35
		return (
			position.y - land.floor_at(next) > 2.4 and position.y - land.floor_at(position) > 0.02
		)
	var early := position + velocity * 0.16 + Vector3.DOWN * GRAVITY * 0.0128
	if early.y - _snow_at(early) < 0.10:
		return false
	var late := position + velocity * 0.36 + Vector3.DOWN * GRAVITY * 0.0648
	return late.y - _snow_at(late) > 0.42


## Where skis come to rest: on the rounded snow, or on a deck.
func _snow_at(at: Vector3) -> float:
	var bottom := land.floor_at(at)
	return bottom if bottom - land.height_at(at.x, at.z) > 0.01 else land.round_at(at.x, at.z).x


func _jump(power: float) -> void:
	_jump_wish = 0.0
	velocity.y = maxf(velocity.y, 0.0) + power
	position.y += 0.05
	jumped.emit()
	_leave_ground()
	_has_jumped = true


func _leave_ground() -> void:
	state = State.AIR
	_air_time = 0.0
	_trick_time = 0.0
	_has_jumped = false
	_whirl = Vector2.ZERO
	spin = 0.0
	flip = 0.0
	drifting = false
	climbing = false


# --- On the ice ----------------------------------------------------------------------------------


func _start_skating() -> void:
	state = State.SKATE
	on_skates = true
	skating.begin()
	_leaned = 0.0
	drifting = false
	tucked = false


func _skate(delta: float) -> void:
	var was_whirling := skating.whirl != 0.0
	var whirls := Input.is_action_pressed("trick")
	velocity = skating.step(delta, velocity, heading, _steer, tucked, whirls)
	heading += skating.turning * delta
	if was_whirling and skating.whirl == 0.0:
		var way := _steer if _steer.length() > 0.2 else velocity
		if way.length() > 0.2:
			_face(way)
	braking = skating.is_braking
	skid = velocity if braking else skating.slip
	var lies := 0.0
	if skating.whirl == 0.0:
		lies = clampf(-skating.turning * speed() / Skating.HOLD, -1.0, 1.0)
	bank = lerpf(bank, lies, 1.0 - exp(-8.0 * delta))
	position += velocity * delta
	_lean(Vector3.UP, 9.0, delta)
	if _meet_banks(delta):
		return
	_stand_on(land.floor_at(position))
	feats.draw_figures(delta)
	if _jump_wish > 0.0:
		_jump(JUMP * 0.92)
	elif not land.is_ice(position):
		state = State.SKI if speed() > 6.0 else State.WALK


## The snow around a rink: whoever only leans on it slides along, everyone else hops over it.
## Returns whether that has happened.
func _meet_banks(delta: float) -> bool:
	var pushes := false
	for oval in land.ovals:
		var away := oval.outside(position)
		if absf(away) > 0.75 or oval.is_open(position):
			continue
		var back := oval.out(position) * (1.0 if away > 0.0 else -1.0)
		var into := -velocity.dot(back)
		pushes = _steer.dot(back) < -0.5
		if into > HOP or (_leaned > 0.55 and pushes):
			_leaned = 0.0
			velocity -= back * maxf(4.5 - into, 0.0)
			_jump(3.9)
			return true
		position += back * (0.75 - absf(away))
		velocity += back * maxf(into, 0.0) * 1.05
	_leaned = _leaned + delta if pushes else 0.0
	return false


# --- In the air ----------------------------------------------------------------------------------


func _fall(delta: float) -> void:
	_air_time += delta
	velocity.y -= GRAVITY * delta
	velocity -= velocity * velocity.length() * (DRAG_TUCKED if tucked else DRAG) * delta
	var trick := Input.is_action_pressed("trick")
	grabbing = false
	if trick:
		_trick_time += delta
		_whirl = Vector2(roundf(spin / TAU), roundf(flip / TAU)) * TAU
		if absf(_stick.x) > 0.4:
			spin += signf(_stick.x) * (11.0 if on_skates else 7.6) * delta
		elif absf(_stick.y) > 0.4:
			flip += signf(_stick.y) * 6.4 * delta
		else:
			grabbing = true
		combo.hold()
	else:
		# Let go and you finish the turn by yourself. A swipe asks for a whole one.
		if spin != _whirl.x or flip != _whirl.y:
			combo.hold()
		spin = move_toward(spin, _whirl.x, 9.0 * delta)
		flip = move_toward(flip, _whirl.y, 9.0 * delta)
		if _steer.length() > 0.2:
			velocity += _steer * 5.0 * delta
			heading = rotate_toward(heading, atan2(-_steer.x, -_steer.z), 1.8 * delta)
	position += velocity * delta
	bank = lerpf(bank, 0.0, 1.0 - exp(-4.0 * delta))
	_lean(Vector3.UP, 4.0, delta)
	if _jump_wish > 0.0 and _air_time < 0.14 and not _has_jumped and not can_open_wing():
		# Pressed just after the edge: that was meant to be a jump.
		_jump(JUMP)
	elif can_open_wing() and _wing_rest <= 0.0 and (_jump_wish > 0.0 or _jump_held > HOLD_TO_FLY):
		_open_wing()
	elif position.y <= _snow_at(position + Vector3.UP * 0.5):
		_land()


## A whole turn or flip, asked for with a swipe.
func whirl(way: Vector2) -> void:
	if state != State.AIR:
		return
	if absf(way.x) > absf(way.y):
		_whirl.x += signf(way.x) * TAU
	else:
		_whirl.y += signf(way.y) * TAU
	_trick_time += 0.3


func can_open_wing() -> bool:
	return state == State.AIR and position.y - land.floor_at(position) > WING_ROOM


func _land() -> void:
	position.y = _snow_at(position + Vector3.UP * 0.5)
	var deck := land.deck_at(position)
	var ground := land.normal_at(position.x, position.z) if deck == null else Vector3.UP
	var hit := -velocity.dot(ground)
	velocity = (velocity + ground * maxf(hit, 0.0)).limit_length(FASTEST)
	var turns := roundi(absf(spin) / TAU * 2.0) * 180
	var flips := roundi(absf(flip) / TAU)
	if absf(wrapf(flip, -PI, PI)) > 1.5:
		# Landed upside down. Snow is soft: you just stop.
		spin = 0.0
		flip = 0.0
		_fall_over(velocity * 0.7)
		return
	if flips > 0:
		combo.add("Backflip" if flips == 1 else "%d Backflips" % flips, 350 * flips)
	if turns >= 360:
		var usual := "%d Spin" % turns
		combo.add(TURN_NAMES.get(turns, usual) if on_skates else usual, turns)
	if grabbing or (_trick_time > 0.45 and turns < 360 and flips == 0):
		combo.add("Grab", 160)
	if _air_time > 1.1:
		combo.add("Big Air", int(_air_time * 130.0))
	spin = 0.0
	flip = 0.0
	grabbing = false
	_turning = 0.0
	landed.emit(hit)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var is_slow := flat.length() < 3.0
	if deck == null and land.is_ice(position) and (on_skates or flat.length() < SKATES_ON):
		_start_skating()
	else:
		state = State.WALK if deck != null or (is_slow and ground.y > 0.97) else State.SKI
	if state == State.SKI:
		if hit > 17.0:
			velocity *= 0.65
	if state != State.WALK and flat.length() > 5.0 and flat.normalized().dot(forward()) < -0.2:
		_face(flat)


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
	_lean(Vector3.UP, 6.0, delta)
	bank = 0.0
	drifting = false
	if _down <= 0.0:
		_turning = 0.0
		var ground := land.normal_at(position.x, position.z)
		if land.deck_at(position) != null or ground.y > 0.97:
			state = State.WALK
			return
		# Back on the skis, facing down the hill.
		state = State.SKI
		_face(ground)
		velocity = forward() * 2.0


# --- Under the wing ------------------------------------------------------------------------------


func _open_wing() -> void:
	_jump_wish = 0.0
	_wing_rest = 0.35
	state = State.GLIDE
	_hold_time = 0.0
	spin = 0.0
	flip = 0.0
	grabbing = false
	if Vector2(velocity.x, velocity.z).length() > 3.0:
		_face(velocity)
	flight.begin(velocity)
	wing_opened.emit()


func close_wing() -> void:
	_wing_rest = 0.35
	state = State.AIR
	_air_time = 1.0
	_trick_time = 0.0
	_has_jumped = true
	_whirl = Vector2.ZERO
	_jump_held = -10.0  # holding on does not open it again
	wing_closed.emit()


func _glide(delta: float) -> void:
	var hand := _stick
	if Input.is_action_pressed("trick"):
		hand.y = 1.0
	var home := _way_home()
	if home != 0.0:
		hand.x = home
	var bottom := land.floor_at(position)
	var rises := 0.0
	if position.y - bottom < 12.0:
		# The ground a moment ahead matters, not the one already passed.
		var form := land.round_at(position.x + velocity.x * 0.35, position.z + velocity.z * 0.35)
		rises = form.y * velocity.x + form.z * velocity.z
	flight.step(delta, hand, tucked, position.y - bottom, rises)
	heading += flight.turning * delta
	bank = flight.lean / Flight.LEAN
	updraft = lerpf(updraft, _updraft_at(position), 1.0 - exp(-2.2 * delta))
	var way := flight.speed()
	velocity = forward() * way.x + Vector3.UP * (way.y + updraft)
	position += velocity * delta
	_lean(Vector3.UP, 5.0, delta)
	bottom = land.floor_at(position)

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
	elif position.y <= bottom + 0.1:
		_air_time = 0.0
		_trick_time = 0.0
		wing_closed.emit()
		if speed() > 9.0:
			combo.add("Smooth Landing", 120)
		_land()


## Near the edge of the map the wind turns the wing round: -1 to the left, 1 to the right, or 0.
func _way_home() -> float:
	if maxf(absf(position.x), absf(position.z)) < EDGE - 75.0:
		return 0.0
	var off := wrapf(atan2(position.x, position.z) - heading, -PI, PI)
	return -signf(off) if absf(off) > 1.1 else 0.0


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


## Called when the player asks for a ride. The rider goes to the platform alone and gets into the
## next car.
func wait_for(which: Lift, path: Array[Vector3]) -> void:
	lift = which
	state = State.WAIT
	_path = path
	_let_go = false
	climbing = false
	drifting = false
	bank = 0.0
	combo.finish()


## True once the rider stands where the cars come by.
func is_at_car() -> bool:
	return state == State.WAIT and _path.is_empty()


func _go_to_car(delta: float) -> void:
	var want := Vector3.ZERO
	var pace := RUN_SPEED * 1.1 if lift else Pastime.WALK
	if not _path.is_empty():
		var to := (_path[0] - position) * Vector3(1, 0, 1)
		if to.length() < (0.5 if _path.size() == 1 else 1.4):
			_path.pop_front()
		else:
			want = to.normalized() * minf(pace, (2.0 if lift else 0.9) + to.length() * 3.0)
			heading = lerp_angle(heading, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * delta))
	else:
		var goal := lift.facing() if lift else pastime.facing()
		heading = lerp_angle(heading, goal, 1.0 - exp(-6.0 * delta))
		if lift == null and pastime.is_there(self, delta):
			state = State.PASTIME
			pastime.start()
			return
	velocity = Vector3(velocity.x, 0.0, velocity.z).lerp(want, 1.0 - exp(-9.0 * delta))
	position += velocity * delta
	_stand_on(land.floor_at(position + Vector3.UP * 0.5))
	_lean(Vector3.UP, 9.0, delta)
	# Any new push on the stick means the player has changed their mind.
	_let_go = _let_go or _stick.length() < 0.2
	if (_let_go and _stick.length() > 0.5) or _jump_wish > 0.0:
		_jump_wish = 0.0
		lift = null
		_path.clear()
		state = State.WALK


## Goes there by foot. Then the pastime begins.
func stroll(path: Array[Vector3]) -> void:
	wait_for(null, path)
	velocity = velocity.limit_length(Pastime.WALK)


func _enjoy(delta: float) -> void:
	_let_go = _let_go or _stick.length() < 0.2
	if pastime.step(self, (_let_go and _stick.length() > 0.4) or _jump_wish > 0.0, delta):
		state = State.WALK
		_jump_wish = 0.0


func board(which: Lift) -> void:
	lift = which
	state = State.RIDE
	velocity = Vector3.ZERO
	_boarding = 0.0
	_board_from = position
	_path.clear()
	boarded.emit()


func _ride(delta: float) -> void:
	var seat := lift.seat()
	if _boarding < 1.0:
		_boarding = minf(_boarding + delta * 1.8, 1.0)
		var t := smoothstep(0.0, 1.0, _boarding)
		seat.origin = _board_from.lerp(seat.origin, t) + Vector3.UP * sin(t * PI) * 1.2
	velocity = ((seat.origin - position) / delta).limit_length(30.0)
	position = seat.origin
	heading = lerp_angle(heading, seat.basis.get_euler().y, 1.0 - exp(-10.0 * delta))
	up = Vector3.UP
	bank = 0.0
	lift.hurry = tucked
	if _jump_wish > 0.0:
		_jump_wish = 0.0
		hop_off()


## Leave the car anywhere. In mid-air that means falling, with time to open the wing.
func hop_off() -> void:
	var stop := lift.stop_near(position)
	var out := lift.way_out()
	lift.release()
	lift = null
	if stop != Vector3.INF:
		# Hop onto the platform, towards the stairs.
		var time := 0.75
		velocity = (stop - position) / time + Vector3.UP * GRAVITY * time / 2.0
		_face(out)
		_leave_ground()
		_has_jumped = true
		return
	velocity = velocity * 0.6 + Vector3.UP * 3.0 + forward().cross(Vector3.UP) * 3.5
	_leave_ground()
	_has_jumped = true


# --- The world pushes back -----------------------------------------------------------------------


func _stay_between_rails() -> void:
	var bridge := land.deck_at(_before)
	if bridge and bridge.is_bridge:
		position = bridge.between_rails(position)


func _turn_back_at_edge(delta: float) -> void:
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var over := absf(position[axis]) - EDGE + 45.0
		if over > 0.0:
			var side := signf(position[axis])
			if velocity[axis] * side > -6.0:
				velocity[axis] -= side * over * 1.3 * delta
			if over > 45.0:
				position[axis] = side * EDGE
				velocity[axis] = minf(velocity[axis] * side, 0.0) * side


## Nobody skis through the beams under a station. On foot you climb up onto it.
func _keep_out_of_stations() -> void:
	if state == State.WALK:
		return
	for deck in land.decks:
		var out := deck.push_out(position, 0.5)
		if out != Vector3.ZERO:
			position += out
			var way := out.normalized()
			velocity -= way * minf(velocity.dot(way), 0.0) * 1.1


func _bump_into_things() -> void:
	var hit := land.touching(position, 0.40 if state == State.WALK else 0.55)
	if hit.z <= 0.0:
		return
	var out := Vector3(position.x - hit.x, 0.0, position.z - hit.y).normalized()
	position += out * hit.z
	bump(out, 0.0)


## Something solid or somebody is in the way. out: away from it. theirs: how fast it comes closer
## by itself.
func bump(out: Vector3, theirs: float) -> void:
	var into := -velocity.dot(out)
	if into + theirs <= 0.0:
		return
	velocity += out * into * 1.15
	if into + theirs > HARD_HIT and state != State.GLIDE and state != State.FALL:
		_fall_over(velocity * 0.45 + out * into * 0.2 + Vector3.UP * 1.5)
	elif into + theirs > 5.0 and _bump_rest <= 0.0:
		_bump_rest = 0.5
		velocity *= 0.72
		combo.drop()
		bumped.emit()


## Other people can only run into somebody who is there to be run into.
func can_be_touched() -> bool:
	return height < 3.0 and state not in [State.WAIT, State.RIDE, State.FALL, State.PASTIME]


## Ran into somebody. out: from them to here. theirs: how fast they came closer. deep: how far the
## two overlap. People are softer than trees, but nobody stays on their feet at full speed.
func meet(out: Vector3, theirs: float, deep: float) -> void:
	position += out * deep
	var hard := theirs - velocity.dot(out)
	if hard > SOFT_HIT and state in [State.SKI, State.SKATE, State.AIR]:
		_fall_over(velocity * 0.6 + out * hard * 0.35 + Vector3.UP * 1.5)
	elif hard > 0.0:
		velocity += out * minf(hard, 3.0) * 0.6


## Pushing and pushing without getting anywhere? Then the trees let you through for a moment.
func _notice_being_stuck(delta: float) -> void:
	if _steer.length() < 0.4 or not on_snow() or position.distance_squared_to(_stuck_at) > 2.0:
		_stuck_time = 0.0
		_stuck_at = position
		return
	_stuck_time += delta
	if _stuck_time > 1.0:
		_stuck_time = 0.0
		_squeeze = 1.0
