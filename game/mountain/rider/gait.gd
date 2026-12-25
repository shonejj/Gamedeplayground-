class_name Gait
extends RefCounted
## How the body moves on foot: every step, and the hands on the rock.

const RUNNING: Array[float] = [
	0.880, 0.22, 0.09, 0.0, 0.25, -0.38, -0.20, 0.05, -0.75, 0.65, 0.0, 0.0, 0.02
]
const CLIMBING: Array[float] = [
	0.800, 0.45, 0.15, 0.0, 0.22, 0.05, -0.38, 0.0, -0.8, -0.5, 0.0, 0.0, 0.35
]

var body: RiderBody
var rider: Rider
var figure: Figure

var _stride := 0.0
var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _is_planted: Array[bool] = [false, false]
var _is_down: Array[bool] = [false, false]


func _init(of: RiderBody) -> void:
	body = of
	rider = of.rider
	figure = of.figure


## Start again with both feet under the body.
func begin() -> void:
	_is_planted = [false, false]


func goal() -> Array[float]:
	if rider.climbing:
		return CLIMBING
	return RUNNING if rider.speed() > 2.0 else RiderBody.STAND


## Where a boot stands right now, or null while it is lifted.
func boot(i: int) -> Variant:
	return _planted[i] if _is_down[i] else null


## Puts the whole figure into its pose.
func take_pose(delta: float) -> void:
	var pose := body._pose
	var shaken := body._hips.at
	figure.has_poles = not rider.climbing
	figure.knees = [Vector3.ZERO, Vector3.ZERO]
	figure.elbows = [Vector3.ZERO, Vector3.ZERO]
	var lift := _walk(delta)
	var height := clampf(pose[RiderBody.HEIGHT] + shaken.y + lift, 0.42, 0.93)
	var from := figure.feet[0].origin
	var to := figure.feet[1].origin
	var roll := body._roll
	var hips := Vector3((from.x + to.x) * 0.15, minf(from.y, to.y), 0.0)
	hips += Vector3(sin(roll) * height, cos(roll) * height, 0.0)
	hips += Vector3(shaken.x, 0.0, shaken.z + pose[RiderBody.LEAN] * 0.15)
	figure.hips = Transform3D(
		Basis(Vector3.BACK, -roll * 0.55) * Basis(Vector3.RIGHT, -pose[RiderBody.LEAN] * 0.38), hips
	)
	figure.bend = Vector3(
		pose[RiderBody.LEAN] * 0.66 - shaken.y * 0.9 + sin(body._time * 1.7) * 0.012,
		sin(_stride * PI) * 0.16 * clampf(rider.speed() / 4.0, 0.0, 1.0),
		roll * 0.40 - body._arms.at.x * 0.8
	)
	body._look_around(0.0)
	figure.solve_trunk()
	_hold_hands()
	figure.solve_limbs()


## Feet that stay where they stepped until it is time for the next step. Returns how much the hips
## go up and down.
func _walk(delta: float) -> float:
	var stance := body._pose[RiderBody.STANCE]
	var place := body._frame.global_transform
	var back := place.affine_inverse()
	var flat := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	var speed := flat.length()
	var climbing := rider.climbing
	var step := lerpf(0.75, 1.75, clampf(speed / Afoot.RUN_SPEED, 0.0, 1.0))
	if climbing:
		step = 0.62
		speed = rider.velocity.length()
	_stride += maxf(speed, 0.0) * delta / step
	# The share of time a foot stays on the ground: long when walking, short when running.
	var stays := lerpf(0.64, 0.36, clampf(speed / 7.0, 0.0, 1.0))
	var way := flat.normalized()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var home := place * Vector3(side * stance, 0.0, 0.0)
		var pitch := 0.0
		var at: Vector3
		if not _is_planted[i]:
			_is_planted[i] = true
			_planted[i] = body._on_floor(home)
		if speed < 0.25:
			# Standing: shuffle back under the body.
			var goal := body._on_floor(home)
			_planted[i] = _planted[i].lerp(goal, 1.0 - exp(-8.0 * delta))
			at = _planted[i]
			_is_down[i] = true
		else:
			var phase := fposmod(_stride * 0.5 + 0.5 * i, 1.0)
			if phase < stays and not _is_down[i]:
				body.stepped.emit(_planted[i])
			_is_down[i] = phase < stays
			if phase < stays:
				at = _planted[i]
				pitch = -smoothstep(stays * 0.55, stays, phase) * 0.55
			else:
				var t := (phase - stays) / (1.0 - stays)
				var rest_of := ((1.0 - t) * (1.0 - stays) + stays * 0.5) * 2.0 * step
				var goal := body._on_floor(home + way * rest_of)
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


func _hold_hands() -> void:
	var from := figure.shoulders()
	var pose := body._pose
	var speed := rider.speed()
	var walks := rider.state == Rider.State.WALK
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand := Vector3(
			side * pose[RiderBody.HAND_X], pose[RiderBody.HAND_Y], pose[RiderBody.HAND_Z]
		)
		var pole := Vector3(
			side * pose[RiderBody.POLE_X], pose[RiderBody.POLE_Y], pose[RiderBody.POLE_Z]
		)
		if walks and speed > 0.25:
			var swing := cos((_stride + i) * PI + 0.5)
			if rider.climbing:
				hand += Vector3(0.0, swing * 0.20, -absf(swing) * 0.05)
			else:
				var wide := clampf(speed / 6.0, 0.3, 1.0)
				hand += Vector3(0.0, absf(swing) * 0.07 * wide, swing * 0.26 * wide)
				pole.z += swing * 0.2
		elif speed < 0.3:
			hand += Vector3(0.0, sin(body._time * 1.7) * 0.008, 0.0)
		hand += body._arms.at * (0.4 if walks else 1.0)
		figure.hands[i] = from * hand
		figure.poles[i] = from.basis * pole
