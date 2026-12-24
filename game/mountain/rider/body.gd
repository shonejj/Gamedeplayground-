class_name RiderBody
extends Node3D
## The little figure you see. Poses are worked out from what the rider is doing, so the legs always
## fit the slope and every move blends into the next.

## Names of the numbers that make up a pose.
enum { HIPS, LEAN, STANCE, STAGGER, ARM_OUT, ARM_FORWARD, ELBOW, POLES, FEET, HEAD }

const SIZE := 1.4
const LEG := 0.42
const ANKLE := 0.10
const WING_TIME := 0.5

const STAND: Array[float] = [0.92, 0.04, 0.12, 0.0, 0.16, 0.05, 0.35, 0.0, 0.0, 0.0]
const SKIING: Array[float] = [0.74, 0.50, 0.17, 0.05, 0.35, 0.55, 0.75, 0.9, 0.0, -0.35]
const TUCKED: Array[float] = [0.60, 1.02, 0.16, 0.02, 0.10, 1.15, 1.25, 1.35, 0.0, -0.85]
const DRIFTING: Array[float] = [0.66, 0.42, 0.24, 0.16, 0.95, 0.35, 0.45, 0.7, 0.0, -0.25]
const FLYING: Array[float] = [0.76, 0.35, 0.18, 0.0, 1.15, 0.25, 0.35, 0.6, 0.15, -0.2]
const GRABBING: Array[float] = [0.50, 0.95, 0.20, 0.0, 0.25, 0.25, 0.10, 0.4, 0.35, -0.5]
const GLIDING: Array[float] = [0.80, -0.20, 0.13, 0.0, 0.42, 2.75, 0.35, 0.0, 0.75, 0.2]
const DIVING: Array[float] = [0.84, 0.55, 0.12, 0.0, 0.35, 2.35, 0.55, 0.0, -0.25, -0.35]
const SITTING: Array[float] = [0.52, 0.06, 0.13, 0.0, 0.20, 0.45, 0.8, 0.3, 1.25, 0.0]
const CLIMBING: Array[float] = [0.80, 0.55, 0.16, 0.0, 0.25, 1.45, 0.75, 0.4, 0.0, -0.35]

@export var rider: Rider

var wing: MeshInstance3D
var wing_open := 0.0

var _pose: Array[float] = STAND.duplicate()
var _tumble := Node3D.new()  # turns for spins and flips, around the middle of the body
var _hips := Node3D.new()
var _torso := Node3D.new()
var _head: MeshInstance3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _skis: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _poles: Array[MeshInstance3D] = []
var _carried := Node3D.new()
var _stride := 0.0
var _skid := 0.0
var _roll := 0.0


func _ready() -> void:
	var frame := Node3D.new()
	frame.scale = Vector3.ONE * SIZE
	add_child(frame)
	frame.add_child(_tumble)
	_tumble.add_child(_hips)
	Kit.put(_hips, "r_hips", "sky")
	_torso.position.y = 0.12
	_hips.add_child(_torso)
	Kit.put(_torso, "r_torso", "sky")
	_head = Kit.put(_torso, "r_head", "sky")
	_head.position.y = 0.64
	for side: float in [-1.0, 1.0]:
		var thigh := Kit.put(_hips, "r_thigh", "sky")
		var shin := Kit.put(thigh, "r_shin", "sky")
		shin.position.y = -LEG
		var ski := Kit.put(shin, "r_ski", "sky")
		ski.position.y = -LEG - ANKLE
		_thighs.append(thigh)
		_shins.append(shin)
		_skis.append(ski)
		var arm := Kit.put(_torso, "r_upper", "sky")
		arm.position = Vector3(side * 0.28, 0.52, 0.0)
		var hand := Kit.put(arm, "r_lower", "sky")
		hand.position.y = -0.3
		var pole := Kit.put(hand, "r_pole", "sky")
		pole.position.y = -0.3
		_arms.append(arm)
		_hands.append(hand)
		_poles.append(pole)
	# Skis are carried on the back while walking.
	_torso.add_child(_carried)
	_carried.position = Vector3(0.0, 0.42, 0.40)
	for side: float in [-1.0, 1.0]:
		var ski := Kit.put(_carried, "r_ski", "sky")
		ski.position.x = side * 0.09
		ski.rotation = Vector3(PI / 2.0, 0.0, side * 0.16)
	wing = Kit.put(self, "wing", "wing")
	wing.position.y = 1.2
	wing.visible = false


func set_wing(id: String) -> void:
	wing.mesh = Kit.mesh(id)


func _process(delta: float) -> void:
	var state := rider.state
	var speed := rider.speed()
	position = rider.visible_position
	var on_skis := (
		state != Rider.State.WALK and state != Rider.State.WAIT and state != Rider.State.RIDE
	)

	# Which way up and which way round.
	var up := rider.up
	var ahead := rider.forward()
	ahead = (ahead - up * ahead.dot(up)).normalized()
	var want := Basis.looking_at(ahead, up)
	basis = basis.orthonormalized().slerp(want, 1.0 - exp(-16.0 * delta))
	var slide := 0.0
	if state == Rider.State.SKI and speed > 3.0:
		slide = clampf(rider.velocity.normalized().dot(basis.x) * 1.6, -1.1, 1.1)
		if rider.drifting:
			slide = clampf(slide * 1.5 - rider.bank * 0.5, -1.3, 1.3)
	_skid = lerpf(_skid, slide, 1.0 - exp(-9.0 * delta))
	var roll := -rider.bank * (0.85 if state == Rider.State.GLIDE else 0.55)
	_roll = lerpf(_roll, roll, 1.0 - exp(-8.0 * delta))
	var turned := Basis(Vector3.UP, -rider.spin + _skid * 0.5) * Basis(Vector3.RIGHT, rider.flip)
	var pivot := Vector3(0.0, 0.85, 0.0)
	_tumble.transform = Transform3D(turned * Basis(Vector3.BACK, _roll), Vector3.ZERO)
	_tumble.position = pivot - _tumble.basis * pivot if state == Rider.State.AIR else Vector3.ZERO

	var goal := _goal_pose(state)
	for i in goal.size():
		_pose[i] = lerpf(_pose[i], goal[i], 1.0 - exp(-10.0 * delta))
	_stride += speed * delta * (3.4 if rider.climbing else 1.55)
	_apply(state, speed)

	for i in 2:
		_skis[i].visible = (
			on_skis or (state == Rider.State.RIDE and rider.lift.plan.kind == "chair")
		)
	_carried.visible = not _skis[0].visible

	var is_open := state == Rider.State.GLIDE
	wing_open = move_toward(
		wing_open, 1.0 if is_open else 0.0, delta / (WING_TIME if is_open else 0.25)
	)
	wing.visible = wing_open > 0.0
	if wing.visible:
		var t := wing_open
		var pop := 1.0 + sin(t * PI) * 0.12
		var spread := smoothstep(0.0, 1.0, t) * pop
		wing.basis = (
			(Basis(Vector3.BACK, _roll * 1.1) * Basis(Vector3.RIGHT, (1.0 - t) * 1.5))
			. scaled_local(
				Vector3(maxf(spread, 0.05), maxf(0.35 + 0.65 * spread, 0.05), maxf(spread, 0.05))
			)
		)


func _goal_pose(state: Rider.State) -> Array[float]:
	match state:
		Rider.State.SKI:
			return DRIFTING if rider.drifting else (TUCKED if rider.tucked else SKIING)
		Rider.State.AIR:
			return GRABBING if rider.grabbing else FLYING
		Rider.State.GLIDE:
			return DIVING if rider.tucked else GLIDING
		Rider.State.RIDE:
			return SITTING if rider.lift.plan.kind == "chair" else STAND
	return CLIMBING if rider.climbing else STAND


func _apply(state: Rider.State, speed: float) -> void:
	var time := Time.get_ticks_msec() * 0.001
	var swing := 0.0
	var bob := sin(time * 2.2) * 0.008
	if state == Rider.State.WALK:
		swing = clampf(speed / 3.0, 0.0, 1.0) if not rider.climbing else 1.0
		bob += absf(sin(_stride)) * 0.05 * swing
	_hips.position = Vector3(0.0, _pose[HIPS] + bob, _pose[LEAN] * 0.16)
	_torso.rotation.x = -_pose[LEAN]
	_head.rotation.x = -_pose[HEAD]
	_head.rotation.y = sin(time * 0.7) * 0.25 if speed < 0.5 else 0.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var phase := _stride + (0.0 if i == 0 else PI)
		var step := sin(phase) * swing
		var raise := maxf(cos(phase), 0.0) * swing
		# Where the ankle should be, seen from the hip.
		var reach := 0.24 if not rider.climbing else 0.12
		var foot := Vector2(
			-step * reach + side * _pose[STAGGER],
			ANKLE + raise * (0.12 if not rider.climbing else 0.26)
		)
		foot.x -= _pose[LEAN] * 0.16
		var down := _pose[HIPS] + bob - foot.y
		var swung := Vector2(foot.x, down).rotated(_pose[FEET])
		var length := clampf(swung.length(), 0.2, 2.0 * LEG - 0.005)
		var bend := acos(length / (2.0 * LEG))
		var base := atan2(-swung.x, swung.y)
		_thighs[i].position = Vector3(side * 0.1, 0.0, 0.0)
		_thighs[i].rotation = Vector3(base + bend, 0.0, side * (_pose[STANCE] - 0.1) * 1.2)
		_shins[i].rotation.x = -2.0 * bend
		_skis[i].rotation.x = -base + bend + _pose[FEET] * 0.35
		_skis[i].rotation.y = _skid * 0.45 - (side * 0.12 if rider.grabbing else 0.0)

		var arm := -step * 0.55
		if rider.climbing:
			arm = sin(phase) * 0.5
		_arms[i].rotation = Vector3(_pose[ARM_FORWARD] + arm, 0.0, side * _pose[ARM_OUT])
		_hands[i].rotation.x = _pose[ELBOW]
		_poles[i].visible = state != Rider.State.GLIDE and state != Rider.State.RIDE
		_poles[i].rotation.x = -_pose[ARM_FORWARD] - arm - _pose[ELBOW] + _pose[LEAN] - _pose[POLES]
