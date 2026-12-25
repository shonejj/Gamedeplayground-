class_name RiderBody
extends Node3D
## The body you see: a real skeleton that reacts to what the rider does.
##
## Nothing is a recorded animation. Feet stand on the snow, hips ride on springs above them, the
## back and arms follow a moment later, and legs and arms bend to fit. A hard crash lets go of all
## that and the body tumbles, see Tumble.

## A boot has come down on the ground.
signal stepped(at: Vector3)
## Both poles push into the snow.
signal poled
## One skate pushes off the ice.
signal stroked

## Numbers that make up a pose, in metres and radians. Hands are measured from the shoulders.
enum {
	HEIGHT,
	LEAN,
	STANCE,
	STAGGER,
	HAND_X,
	HAND_Y,
	HAND_Z,
	POLE_X,
	POLE_Y,
	POLE_Z,
	FEET_Z,
	FEET_PITCH,
	LOOK
}

const TAP := 0.34  # seconds a pole touches the snow before a turn
const SIZE := 1.25  # people are a little larger than life, or you would lose sight of them
const WING_TIME := 0.7
const BLADE := Figure.BLADE_HIGH
const LINES := 6.2  # metres from the shoulders up to the wing

const STAND: Array[float] = [
	0.915, 0.04, 0.11, 0.0, 0.27, -0.47, -0.13, 0.10, -1.0, 0.16, 0.0, 0.0, 0.02
]
const RUNNING: Array[float] = [
	0.880, 0.22, 0.09, 0.0, 0.25, -0.38, -0.20, 0.05, -0.75, 0.65, 0.0, 0.0, 0.02
]
const CLIMBING: Array[float] = [
	0.800, 0.45, 0.15, 0.0, 0.22, 0.05, -0.38, 0.0, -0.8, -0.5, 0.0, 0.0, 0.35
]
const SKIING: Array[float] = [
	0.740, 0.52, 0.15, 0.05, 0.36, -0.30, -0.36, 0.14, -0.42, 0.90, 0.0, 0.0, 0.03
]
const TUCKED: Array[float] = [
	0.560, 1.12, 0.14, 0.02, 0.11, -0.10, -0.46, 0.06, -0.06, 1.0, 0.0, 0.0, 0.05
]
const DRIFTING: Array[float] = [
	0.660, 0.42, 0.21, 0.15, 0.52, -0.16, -0.26, 0.45, -0.55, 0.70, 0.0, 0.0, 0.0
]
const FLYING: Array[float] = [
	0.720, 0.42, 0.16, 0.0, 0.54, -0.10, -0.22, 0.45, -0.60, 0.65, -0.06, 0.10, -0.12
]
const GRABBING: Array[float] = [
	0.480, 0.90, 0.17, 0.0, 0.42, -0.12, -0.20, 0.35, -0.40, 0.80, -0.14, 0.30, -0.15
]
const GLIDING: Array[float] = [
	0.580, -0.04, 0.11, 0.0, 0.30, 0.30, -0.10, 0.0, -1.0, 0.0, -0.46, 0.14, -0.10
]
const DIVING: Array[float] = [
	0.740, 0.40, 0.10, 0.0, 0.24, 0.24, -0.16, 0.0, -1.0, 0.0, 0.05, -0.15, -0.30
]
const SKATING: Array[float] = [
	0.800, 0.36, 0.10, 0.0, 0.34, -0.34, -0.10, 0.0, -1.0, 0.0, 0.0, 0.0, 0.05
]
const SPRINTING: Array[float] = [
	0.690, 0.92, 0.10, 0.0, 0.26, -0.40, -0.14, 0.0, -1.0, 0.0, 0.0, 0.0, 0.0
]
const HALTING: Array[float] = [
	0.700, 0.34, 0.17, 0.0, 0.46, -0.16, -0.30, 0.0, -1.0, 0.0, 0.0, 0.0, 0.0
]
const RESTING: Array[float] = [
	0.905, 0.06, 0.10, 0.0, 0.28, -0.42, -0.14, 0.0, -1.0, 0.0, 0.0, 0.0, 0.0
]
const WHIRLING: Array[float] = [
	0.925, -0.02, 0.05, 0.0, 0.10, 0.56, -0.08, 0.0, -1.0, 0.0, 0.0, 0.0, -0.10
]
const LEAPING: Array[float] = [
	0.860, 0.02, 0.05, 0.05, 0.10, -0.16, -0.24, 0.0, -1.0, 0.0, 0.0, -0.35, 0.0
]
const SITTING: Array[float] = [
	0.420, 0.02, 0.11, 0.0, 0.20, -0.42, -0.26, 0.05, -0.90, -0.10, -0.40, 0.10, 0.0
]

@export var rider: Rider

var figure := Figure.new()
var ride: RidePoses  # boards and sledges
var wing: MeshInstance3D
var wing_open := 0.0
## 0 to 1: how much snow sticks to the clothes.
var snowy := 0.0

var _frame := Node3D.new()
var _blades: Array[MeshInstance3D] = []
var _look: ShaderMaterial
var _pose: Array[float] = STAND.duplicate()
var _state := Rider.State.WALK
var _time := 0.0
var _speed_before := Vector3.ZERO
var _shaken := Vector3.ZERO
var _hips := Spring.new(13.0, 0.42)
var _arms := Spring.new(10.0, 0.30)
var _swing := Spring.new(1.7, 0.24)  # hanging under the wing
var _whirled := Vector2.ZERO  # spin and flip as drawn
var _roll := 0.0
var _skid := 0.0
var _turned := 0.0
var _air := 0.0  # 0 standing on the feet, 1 hanging from the hips
var _hang := 0.90  # height of the hips when they are not carried by the feet
var _stride := 0.0
var _push_before := 0.0
var _strokes := 0
var _weight := 0.0  # which skate carries the body: -1 the left one, 1 the right one
var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _is_planted: Array[bool] = [false, false]
var _edge := 0.0  # -1 while turning left, 1 right
var _tap := 0.0  # seconds left of a pole's touch
var _is_down := [false, false]
var _old: Array[Transform3D] = []  # the pose before the last change, fading out
var _fade := 0.0
var _fade_time := 0.3
var _tumble := Tumble.new()


func _ready() -> void:
	_frame.scale = Vector3.ONE * SIZE
	add_child(_frame)
	var scene := (load("res://mountain/world/people.glb") as PackedScene).instantiate()
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.owner = null
	skeleton.get_parent().remove_child(skeleton)
	_frame.add_child(skeleton)
	scene.free()
	figure.wear(skeleton)
	figure.skis = Figure.Skis.CARRIED
	_look = People.material(false)
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			child.material_override = _look
			child.custom_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 6, 6))
	for i in 2:
		_blades.append(Kit.put(_frame, "skate_blade", "sky"))
	ride = RidePoses.new(self)
	wing = Kit.put(self, "wing", "wing")
	wing.visible = false
	rider.landed.connect(_on_landed)
	rider.fell.connect(_on_fell)


func set_wing(id: String) -> void:
	wing.mesh = Kit.mesh(id)


func _on_landed(hard: float) -> void:
	_hips.speed.y -= clampf(hard, 0.0, 16.0) * 0.36
	_arms.speed.y -= clampf(hard, 0.0, 16.0) * 0.30


func _on_fell(push: Vector3) -> void:
	var over := push.cross(Vector3.UP).normalized() * -minf(push.length() * 0.32, 5.0)
	_tumble.start(figure, _frame.global_transform, push + Vector3.UP * 2.0, over)
	snowy = 0.7


## Where the skis touch the snow, for tracks and spray. Empty while they do not.
func skis_on_snow() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if rider.gear.kind != Gear.Kind.SKIS:
		return out
	if _state == Rider.State.SKI and rider.land.deck_at(rider.position) == null:
		for foot in figure.feet:
			out.append(_frame.global_transform * foot)
	return out


## Where a skate cuts the ice right now, or null while it is lifted.
func blade_on_ice(i: int) -> Variant:
	if _state != Rider.State.SKATE or figure.feet[i].origin.y > BLADE + 0.025:
		return null
	return _frame.global_transform * figure.feet[i]


## Where a boot stands right now, or null while it is lifted.
func boot_on_ground(i: int) -> Variant:
	if _state != Rider.State.WALK or not _is_down[i]:
		return null
	return Transform3D(_frame.global_basis.orthonormalized(), _planted[i])


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	var state := rider.state
	if state != _state:
		_change(state)
	ride.begin(delta)
	_turn(delta)
	_feel(delta)
	var goal := _skating_pose() if rider.on_skates else _goal_pose()
	var quick := 1.0 - exp(-9.0 * delta)
	for i in goal.size():
		_pose[i] = lerpf(_pose[i], goal[i], quick)
	if state == Rider.State.FALL:
		_tumble.step(delta, rider.land, Rider.GRAVITY, rider.visible_position)
		_tumble.pose(figure, _frame.global_transform)
		ride.fall(delta)
		figure.solve()
	else:
		_take_pose(delta)
	if _fade > 0.0:
		_fade = maxf(_fade - delta / _fade_time, 0.0)
		figure.blend(_old, smoothstep(0.0, 1.0, _fade))
	figure.show()
	ride.show(delta)
	for i in 2:
		_blades[i].visible = rider.on_skates
		_blades[i].transform = figure.sole(i)
	snowy = maxf(snowy - delta * 0.10, 0.25 if rider.drifting else 0.0)
	_look.set_shader_parameter("snowy", snowy)
	_move_wing(delta)


func _change(state: Rider.State) -> void:
	_fade = 1.0
	_fade_time = 0.55 if _state == Rider.State.FALL else 0.26
	_old = figure.bones.duplicate()
	ride.change(_state, state)
	_state = state
	_is_planted = [false, false]
	wear_skis()
	if state == Rider.State.GLIDE:
		_swing.at = Vector3(0.6, 0.0, 0.0)
		_swing.speed = Vector3.ZERO


## Go on from how the body is now, and take so many seconds to get where it should be.
func fade_from_here(seconds: float) -> void:
	_fade = 1.0
	_fade_time = seconds
	_old = figure.bones.duplicate()
	ride.keep()


## Skis on the feet, on the back or left at home.
func wear_skis() -> void:
	var on_foot := _state == Rider.State.WALK or _state == Rider.State.WAIT
	var is_chair: bool = _state == Rider.State.RIDE and rider.lift.plan.kind == "chair"
	if rider.on_skates or rider.gear.kind != Gear.Kind.SKIS:
		figure.skis = Figure.Skis.HIDDEN
	elif on_foot or (_state == Rider.State.RIDE and not is_chair):
		figure.skis = Figure.Skis.CARRIED
	else:
		figure.skis = Figure.Skis.WORN


## Face where the rider is going, lie down into turns, spin and flip in the air.
func _turn(delta: float) -> void:
	position = rider.visible_position
	var up := rider.visible_up
	var ahead := Vector3(-sin(rider.visible_heading), 0.0, -cos(rider.visible_heading))
	ahead = (ahead - up * ahead.dot(up)).normalized()
	basis = basis.orthonormalized().slerp(Basis.looking_at(ahead, up), 1.0 - exp(-22.0 * delta))
	var speed := rider.speed()
	var slide := 0.0
	if _state == Rider.State.SKI and speed > 3.0:
		slide = clampf(rider.velocity.normalized().dot(basis.x) * 1.3, -1.1, 1.1)
	_turned = lerpf(_turned, slide, 1.0 - exp(-6.0 * delta))
	# In a drift the skis point across the way you go.
	var across := -rider.bank * 0.75 if rider.drifting else 0.0
	if rider.braking:
		across = 1.15 if across > 0.0 or _skid > 0.0 else -1.15
	_skid = lerpf(_skid, ride.yaw_for(across), 1.0 - exp(-7.0 * delta))
	var lean := rider.gear.lean * (1.18 if rider.drifting else 1.0)
	_roll = lerpf(_roll, rider.bank * lean, 1.0 - exp(-7.0 * delta))
	var turned := Basis.IDENTITY
	var middle := Vector3.ZERO
	if _state == Rider.State.AIR:
		_whirled = Vector2(rider.spin, rider.flip)
	else:
		# What was left of a trick on landing is turned back quickly, but not at once.
		_whirled.x = wrapf(_whirled.x, -PI, PI)
		_whirled.y = wrapf(_whirled.y, -PI, PI)
		_whirled *= exp(-9.0 * delta)
	if _state != Rider.State.GLIDE:
		turned = Basis(Vector3.UP, -_whirled.x) * Basis(Vector3.RIGHT, _whirled.y)
		middle = Vector3(0.0, 0.95 * SIZE, 0.0)
	else:
		turned = (
			Basis(Vector3.UP, -_whirled.x)
			* Basis(Vector3.BACK, -_roll * 0.75 + _swing.at.z)
			* Basis(Vector3.RIGHT, _swing.at.x + _whirled.y)
		)
		middle = Vector3(0.0, 1.35 * SIZE, 0.0)
	_frame.transform = Transform3D(
		turned.scaled_local(Vector3.ONE * SIZE), middle - turned * middle
	)


## Speeding up, braking and bumps shake the hips, the arms and the ropes of the wing.
func _feel(delta: float) -> void:
	var push := (rider.velocity - _speed_before) / maxf(delta, 0.001)
	_speed_before = rider.velocity
	if _state == Rider.State.RIDE or _state == Rider.State.WAIT:
		push = Vector3.ZERO
	_shaken = _shaken.lerp(push.limit_length(40.0), 1.0 - exp(-14.0 * delta))
	var felt := basis.transposed() * -_shaken
	var bumps := Vector3.ZERO
	if _state == Rider.State.SKI:
		# Snow is never quite smooth.
		var fast := clampf(rider.speed() / 24.0, 0.0, 1.0)
		bumps.y = (sin(_time * 23.0) + sin(_time * 37.0 + 1.0)) * 2.6 * fast * fast
	_hips.step(delta, felt * Vector3(0.25, 0.55, 0.25) + bumps)
	_hips.at = _hips.at.clamp(Vector3(-0.16, -0.42, -0.16), Vector3(0.16, 0.14, 0.16))
	_arms.step(delta, felt * 0.32 + bumps * 0.7)
	_arms.at = _arms.at.limit_length(0.26)
	# A pendulum: the wing slows down first, the body swings on.
	_swing.step(delta, Vector3(-felt.z, 0.0, felt.x) / LINES * 1.4)
	_swing.at = _swing.at.clamp(Vector3(-0.7, 0.0, -0.5), Vector3(1.0, 0.0, 0.5))


func _goal_pose() -> Array[float]:
	match _state:
		Rider.State.SKI:
			return DRIFTING if rider.drifting else (TUCKED if rider.tucked else SKIING)
		Rider.State.AIR:
			return GRABBING if rider.grabbing else FLYING
		Rider.State.GLIDE:
			return DIVING if rider.tucked else GLIDING
		Rider.State.RIDE:
			return SITTING if figure.skis == Figure.Skis.WORN else STAND
	if rider.climbing:
		return CLIMBING
	return RUNNING if rider.speed() > 2.0 else STAND


func _skating_pose() -> Array[float]:
	if _state == Rider.State.AIR:
		return LEAPING
	if rider.skating.whirl != 0.0:
		return WHIRLING
	if rider.braking:
		return HALTING
	if rider.speed() < 1.0 and rider.skating.effort < 0.1:
		return RESTING
	return SPRINTING if rider.tucked else SKATING


func _take_pose(delta: float) -> void:
	if ride.takes_over():
		ride.pose(delta)
		return
	var sits := _state == Rider.State.RIDE and figure.skis == Figure.Skis.WORN
	var floats := _state == Rider.State.AIR or _state == Rider.State.GLIDE or sits
	_air = move_toward(_air, 1.0 if floats else 0.0, delta * 7.0)
	_hang = 0.56 if sits else 0.90
	figure.has_poles = not (
		_state == Rider.State.GLIDE or sits or rider.climbing or rider.on_skates
	)
	figure.has_poles = figure.has_poles and rider.gear.kind == Gear.Kind.SKIS
	figure.knees = [Vector3.ZERO, Vector3.ZERO]
	figure.elbows = [Vector3.ZERO, Vector3.ZERO]
	var walks := _state == Rider.State.WALK or _state == Rider.State.WAIT
	var lift := 0.0
	if walks:
		lift = _walk(delta)
	elif _state == Rider.State.SKATE:
		lift = _skate()
	elif _air < 1.0:
		for i in 2:
			figure.feet[i] = _standing_foot(i)

	# Hips above the feet, or feet below the hips.
	var height := clampf(_pose[HEIGHT] + _hips.at.y + lift, 0.42, 0.93)
	var middle := (figure.feet[0].origin + figure.feet[1].origin) * 0.5
	if walks:
		middle = Vector3(
			middle.x * 0.3, minf(figure.feet[0].origin.y, figure.feet[1].origin.y), 0.0
		)
	elif _state == Rider.State.SKATE:
		# Stopping on the edges, the weight stays behind.
		middle = Vector3(_weight * 0.10, BLADE, 0.26 * minf(absf(_skid), 1.0))
	var from_feet := middle + Vector3(sin(_roll) * height, cos(_roll) * height, 0.0)
	var hung := Vector3(0.0, _hang + _hips.at.y * 0.3, 0.0)
	var hips := from_feet.lerp(hung, _air)
	hips += Vector3(_hips.at.x, 0.0, _hips.at.z + _pose[LEAN] * 0.15 * (1.0 - _air))
	var twist := -_turned * 0.45 + _skid * -0.6
	if _state == Rider.State.SKATE:
		twist = _weight * 0.22
	var lies := _roll * (1.0 - _air)
	figure.hips = Transform3D(
		(
			Basis(Vector3.UP, twist * 0.35)
			* Basis(Vector3.BACK, -lies * 0.55)
			* Basis(Vector3.RIGHT, -_pose[LEAN] * 0.38)
		),
		hips
	)
	var sway := sin(_stride * PI) * 0.16 * clampf(rider.speed() / 4.0, 0.0, 1.0) if walks else 0.0
	figure.bend = Vector3(
		_pose[LEAN] * 0.66 - _hips.at.y * 0.9 + sin(_time * 1.7) * 0.012,
		twist * 0.65 + sway,
		lies * 0.40 - _arms.at.x * 0.8
	)
	_look_around(twist)
	_tap_poles(delta)
	if _air > 0.0:
		_dangle_feet(hips)
	figure.solve_trunk()
	_hold_hands()
	figure.solve_limbs()
	ride.carry(delta)


func _look_around(twist: float) -> void:
	var aside := clampf(rider.bank * -0.55, -0.6, 0.6) + twist * 0.3
	if rider.speed() < 0.6:
		aside = sin(_time * 0.53) * 0.35 + sin(_time * 0.31 + 1.0) * 0.35
	figure.look = (
		Basis(Vector3.UP, aside)
		* Basis(Vector3.RIGHT, _pose[LOOK] - 0.08)
		* Basis(Vector3.BACK, -_roll * 0.25 * (1.0 - _air))
	)


## A ski flat on the snow under one foot, tilted onto its edge.
func _standing_foot(i: int) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	var place := _frame.global_transform
	var turn := Basis(Vector3.UP, _skid)
	# In a turn the inside ski runs a little ahead.
	var ahead_by := side * (_pose[STAGGER] - _roll * 0.09)
	var local := turn * Vector3(side * _pose[STANCE], 0.0, ahead_by)
	if figure.skis != Figure.Skis.WORN:
		return Transform3D(Basis(Vector3.UP, -side * 0.18), local)
	var at := place * local
	var ahead := (place.basis * (turn * Vector3.FORWARD)).normalized()
	var tip := _on_floor(at + ahead * 0.9)
	var tail := _on_floor(at - ahead * 0.9)
	at = _on_floor(at)
	at.y = maxf(at.y, (tip.y + tail.y) * 0.5) - 0.02
	var deck := rider.land.deck_at(rider.position)
	var up := Vector3.UP if deck else rider.land.normal_at(at.x, at.z, 0.8)
	var flat := Basis.looking_at(tip - tail, up) * Basis(Vector3.BACK, -_roll * 0.95)
	return Transform3D(
		place.basis.orthonormalized().transposed() * flat, place.affine_inverse() * at
	)


func _on_floor(at: Vector3) -> Vector3:
	return Vector3(at.x, rider.land.floor_at(at + Vector3.UP * 0.8), at.z)


## Feet that stay where they stepped until it is time for the next step. Returns how much the hips
## go up and down.
func _walk(delta: float) -> float:
	var place := _frame.global_transform
	var back := place.affine_inverse()
	var flat := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	var speed := flat.length()
	var climbing := rider.climbing
	var step := lerpf(0.75, 1.75, clampf(speed / Rider.RUN_SPEED, 0.0, 1.0))
	if climbing:
		step = 0.62
		speed = rider.velocity.length()
	_stride += maxf(speed, 0.0) * delta / step
	# The share of time a foot stays on the ground: long when walking, short when running.
	var stays := lerpf(0.64, 0.36, clampf(speed / 7.0, 0.0, 1.0))
	var way := flat.normalized()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var home := place * Vector3(side * _pose[STANCE], 0.0, 0.0)
		var pitch := 0.0
		var at: Vector3
		if not _is_planted[i]:
			_is_planted[i] = true
			_planted[i] = _on_floor(home)
		if speed < 0.25:
			# Standing: shuffle back under the body.
			var goal := _on_floor(home)
			_planted[i] = _planted[i].lerp(goal, 1.0 - exp(-8.0 * delta))
			at = _planted[i]
			_is_down[i] = true
		else:
			var phase := fposmod(_stride * 0.5 + 0.5 * i, 1.0)
			if phase < stays and not _is_down[i]:
				stepped.emit(_planted[i])
			_is_down[i] = phase < stays
			if phase < stays:
				at = _planted[i]
				pitch = -smoothstep(stays * 0.55, stays, phase) * 0.55
			else:
				var t := (phase - stays) / (1.0 - stays)
				var rest_of := ((1.0 - t) * (1.0 - stays) + stays * 0.5) * 2.0 * step
				var goal := _on_floor(home + way * rest_of)
				at = _planted[i].lerp(goal, smoothstep(0.0, 1.0, t))
				at.y = lerpf(_planted[i].y, goal.y, t)
				at.y += sin(t * PI) * (0.34 if climbing else lerpf(0.10, 0.26, speed / 9.0))
				pitch = lerpf(-0.75, 0.32, smoothstep(0.0, 0.8, t))
				if t > 0.93:
					_planted[i] = goal
		var foot := back * at
		# Never leave a foot behind that the leg cannot reach.
		foot.z = clampf(foot.z, -0.75, 0.75)
		foot.x = clampf(foot.x, -0.35, 0.35)
		figure.feet[i] = Transform3D(
			Basis(Vector3.UP, -side * 0.12) * Basis(Vector3.RIGHT, pitch), foot
		)
	var fast := clampf(speed / 7.0, 0.0, 1.0)
	return cos(_stride * TAU + 0.6) * lerpf(0.012, 0.045, fast) * minf(speed, 1.0)


## Pushes off with one leg while the other one glides, and back again. Returns how much the hips go
## up and down.
func _skate() -> float:
	var skating := rider.skating
	var phase := skating.stroke * PI
	var much := skating.effort
	var is_whirling := skating.whirl != 0.0
	_weight = sin(phase) * lerpf(0.25, 1.0, much) * (0.0 if is_whirling else 1.0)
	if int(skating.stroke) != _strokes:
		_strokes = int(skating.stroke)
		if much > 0.2:
			stroked.emit()
	var across := Basis(Vector3.UP, _skid)
	var edge := Basis(Vector3.BACK, -_roll * 0.9)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# The free leg has just pushed: out to the side and back, off the ice, and in again.
		var free := maxf(-_weight * side, 0.0) * much
		var at := Vector3(side * _pose[STANCE] + _weight * 0.05, BLADE, side * 0.03)
		at += Vector3(side * 0.34, 0.11 * free, 0.34) * free
		at.x -= _roll * 0.16 * free  # in a curve the outer leg steps over the inner one
		var turn := Basis(Vector3.UP, -side * 0.42 * free) * Basis(Vector3.RIGHT, -0.30 * free)
		if is_whirling and i == 1:
			# One foot against the other knee.
			at = Vector3(0.10, 0.40, -0.10)
			turn = Basis(Vector3.RIGHT, -0.75)
			figure.knees[i] = Vector3(0.85, 0.0, -0.55)
		elif is_whirling:
			at = Vector3(0.0, BLADE, 0.0)
		figure.feet[i] = Transform3D(across * edge * turn, across * at)
	return 0.045 * absf(_weight) - 0.02


## In the air and in the harness: legs hang from the hips.
func _dangle_feet(hips: Vector3) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var kick := sin(_time * 1.9 + i * 2.2) * 0.025
		var local := (
			hips
			+ Vector3(
				side * _pose[STANCE] - _arms.at.x * 0.3,
				-_pose[HEIGHT] - _arms.at.y * 0.3,
				_pose[FEET_Z] + kick + side * _pose[STAGGER] + _arms.at.z * 0.8
			)
		)
		var turn := Basis(Vector3.UP, -side * 0.06) * Basis(Vector3.RIGHT, _pose[FEET_PITCH] + kick)
		if rider.grabbing:
			turn = Basis(Vector3.UP, 0.30 * side) * turn
		var there := Transform3D(turn, local)
		figure.feet[i] = figure.feet[i].interpolate_with(there, _air) if _air < 1.0 else there


## A quick touch of the pole where a new turn begins.
func _tap_poles(delta: float) -> void:
	var edge := signf(rider.bank) if absf(rider.bank) > 0.10 else _edge
	_tap = maxf(_tap - delta, 0.0)
	if edge == _edge:
		return
	_edge = edge
	var speed := rider.speed()
	if _state == Rider.State.SKI and speed > 5.0 and speed < 21.0 and not rider.tucked:
		_tap = TAP
		poled.emit()


func _hold_hands() -> void:
	var from := figure.shoulders()
	var speed := rider.speed()
	var walks := _state == Rider.State.WALK
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand := Vector3(side * _pose[HAND_X], _pose[HAND_Y], _pose[HAND_Z])
		var pole := Vector3(side * _pose[POLE_X], _pose[POLE_Y], _pose[POLE_Z])
		if walks and speed > 0.25:
			var swing := cos((_stride + i) * PI + 0.5)
			if rider.climbing:
				hand += Vector3(0.0, swing * 0.20, -absf(swing) * 0.05)
			else:
				var wide := clampf(speed / 6.0, 0.3, 1.0)
				hand += Vector3(0.0, absf(swing) * 0.07 * wide, swing * 0.26 * wide)
				pole.z += swing * 0.2
		elif _state == Rider.State.SKI and rider.is_pushing:
			# Push off with both poles.
			var t := fposmod(_time * 1.05, 1.0)
			if i == 0 and t < _push_before:
				poled.emit()
			if i == 0:
				_push_before = t
			var reach := cos(t * TAU)
			hand += Vector3(-side * 0.06, 0.10 + reach * 0.14, 0.12 - reach * 0.26)
			pole = Vector3(side * 0.05, -1.0, 0.35 - reach * 0.35)
		elif _state == Rider.State.SKI and not rider.tucked:
			# The inside hand drops and reaches for the snow, the outside one lifts.
			hand += Vector3(side * absf(_roll) * 0.08, -side * _roll * 0.20, 0.0)
			if side == _edge:
				var tap := sin(_tap / TAP * PI)
				hand += Vector3(-0.04 * side, 0.02, -0.17) * tap
				pole = pole.lerp(Vector3(side * 0.10, -1.0, -0.10), tap)
		elif _state == Rider.State.SKATE and rider.skating.whirl == 0.0:
			# Arms swing against the legs, and rest wide when the skates just run.
			var much := rider.skating.effort
			var wide := (1.0 - much) * smoothstep(1.0, 5.0, speed)
			hand += Vector3(side * wide * 0.16, wide * 0.10, -side * _weight * 0.34 * much)
			hand += Vector3(-_weight * 0.08 * much, -side * _roll * 0.16, 0.0)
		elif _state == Rider.State.AIR and rider.grabbing and i == 1:
			figure.hands[i] = figure.feet[i] * Vector3(0.06, 0.10, -0.12)
			figure.poles[i] = Vector3(0.3, -0.2, 1.0)
			continue
		elif _state == Rider.State.GLIDE:
			# Pull the brake line on the side you turn to.
			var pull := clampf(rider.bank * side, 0.0, 1.0) * 0.42
			if Input.is_action_pressed("trick"):
				pull = 0.5
			hand += Vector3(side * pull * 0.15, -pull, -pull * 0.12)
		elif _state != Rider.State.SKI and speed < 0.3 and not rider.on_skates:
			hand += Vector3(0.0, sin(_time * 1.7) * 0.008, 0.0)
		hand += _arms.at * (1.0 if not walks else 0.4)
		figure.hands[i] = from * hand
		figure.poles[i] = from.basis * pole


func _move_wing(delta: float) -> void:
	var is_open := _state == Rider.State.GLIDE
	wing_open = move_toward(
		wing_open, 1.0 if is_open else 0.0, delta / (WING_TIME if is_open else 0.35)
	)
	wing.visible = wing_open > 0.0
	if not wing.visible:
		return
	# It leaves the backpack as a bundle, climbs overhead and fills from the middle outwards.
	var t := wing_open
	var filled := smoothstep(0.15, 1.0, t) * (1.0 + sin(t * PI) * 0.10)
	var back := (1.0 - smoothstep(0.0, 0.85, t)) * 1.5
	var turn := Basis(Vector3.BACK, -_roll * 0.95) * Basis(Vector3.RIGHT, back + _swing.at.x * 0.35)
	wing.position = Vector3(0.0, 1.35 * SIZE, 0.0)
	wing.basis = turn.scaled_local(
		Vector3(maxf(filled, 0.06), maxf(0.45 + 0.55 * filled, 0.05), maxf(filled, 0.10))
	)
