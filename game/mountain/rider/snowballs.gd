class_name Snowballs
extends Node3D
## Hold the trick button on foot: the hand goes into the snow and up behind the shoulder. A row of
## dots shows where the ball will fly, further the longer you wait. Let go to throw. It bursts on
## whatever it meets, and people laugh about it.

## A ball has burst here, flying this way.
signal burst(at: Vector3, way: Vector3)

const SCOOP := 0.42  # seconds until the ball is ready
const THROW := 0.36
const RELEASE := 0.11
const SLOW := 9.0  # metres per second
const FAST := 20.0
const CHARGE := 1.1  # seconds
const UPWARD := 0.52  # radians
const GRAVITY := 13.0
const BALL := 0.13
const DOTS := 12
const BALLS := 6

@export var rider: Rider
@export var body: RiderBody
@export var hud: Hud
@export var marks: SnowMarks
@export var powder: Powder
@export var crowd: Crowd

var _in_hand: MeshInstance3D
var _dots: MultiMeshInstance3D
var _balls: Array[Ball] = []
var _next := 0
var _holding := -1.0  # seconds since the button went down; below zero: nothing in the hand
var _throwing := -1.0
var _power := 0.0
var _wants := false  # the button was let go before the ball was ready
var _much := 0.0  # how far the body has gone over to the pose
var _hand := Vector3.ZERO  # smoothed, seen from the shoulders


class Ball:
	var node: MeshInstance3D
	var now := Vector3.ZERO
	var before := Vector3.ZERO
	var velocity := Vector3.ZERO
	var flies := false


func _ready() -> void:
	_in_hand = _ball()
	for i in BALLS:
		var ball := Ball.new()
		ball.node = _ball()
		_balls.append(ball)
	var spots: Array[Transform3D] = []
	spots.resize(DOTS)
	_dots = Kit.many(self, "snowball", spots)
	_dots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dots.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	_dots.visible = false
	body.overlay = _pose


func _ball() -> MeshInstance3D:
	var made := Kit.put(self, "snowball")
	made.scale = Vector3.ONE * BALL
	made.visible = false
	return made


func can_throw() -> bool:
	return (
		rider.state == Rider.State.WALK
		and not rider.climbing
		and not rider.pastime.has_mug
		and rider.land.deck_at(rider.position) == null
		and not hud.offers.uses("trick")
	)


func _physics_process(delta: float) -> void:
	for ball in _balls:
		if ball.flies:
			_fly(ball, delta)
	if not rider.is_physics_processing():
		return
	if _throwing >= 0.0:
		var before := _throwing
		_throwing += delta
		if before < RELEASE and _throwing >= RELEASE:
			_let_fly()
		if _throwing > THROW:
			_throwing = -1.0
	elif _holding >= 0.0:
		if rider.state != Rider.State.WALK or rider.climbing:
			_holding = -1.0
			return
		_holding += delta
		_wants = _wants or not Input.is_action_pressed("trick")
		if _wants and _holding >= SCOOP:
			_power = clampf((_holding - SCOOP) / CHARGE, 0.12, 1.0)
			_holding = -1.0
			_throwing = 0.0
	elif Input.is_action_just_pressed("trick") and can_throw():
		_holding = 0.0
		_wants = false


func _velocity(power: float) -> Vector3:
	var ahead := rider.forward() * cos(UPWARD) + Vector3.UP * sin(UPWARD)
	return ahead * lerpf(SLOW, FAST, power) + rider.velocity * 0.5


func _let_fly() -> void:
	var ball := _balls[_next]
	_next = (_next + 1) % BALLS
	ball.now = _in_hand.global_position
	ball.before = ball.now
	ball.velocity = _velocity(_power)
	ball.flies = true
	ball.node.visible = true
	_in_hand.visible = false
	Soundscape.hit("throw", ball.now, 0.5)


func _fly(ball: Ball, delta: float) -> void:
	ball.before = ball.now
	ball.velocity.y -= GRAVITY * delta
	ball.now += ball.velocity * delta
	var land := rider.land
	var thing := land.touching(ball.now, BALL)
	var hits_ground := ball.now.y <= land.floor_at(ball.now + Vector3.UP * 0.5) + BALL * 0.5
	var hits_somebody := crowd.throw_at(ball.now, ball.velocity)
	if not hits_ground and thing.z <= 0.0 and not hits_somebody:
		return
	ball.flies = false
	ball.node.visible = false
	if hits_ground:
		ball.now.y = land.floor_at(ball.now + Vector3.UP * 0.5)
		if land.deck_at(ball.now) == null and not land.is_ice(ball.now):
			marks.print_at(ball.now, Vector3(0.0, 0.0, 0.16), 0.16, 0.7, 0.8, 1.0)
	Soundscape.hit("splat", ball.now, 0.8)
	powder.puff(ball.now, ball.velocity * 0.35)
	burst.emit(ball.now, ball.velocity)


func _process(_delta: float) -> void:
	var t := Engine.get_physics_interpolation_fraction()
	for ball in _balls:
		if ball.flies:
			ball.node.position = ball.before.lerp(ball.now, t)
	_dots.visible = _holding > SCOOP
	if _dots.visible:
		_show_way()


func _show_way() -> void:
	var speed := _velocity(clampf((_holding - SCOOP) / CHARGE, 0.12, 1.0))
	var from := _in_hand.global_position
	var land := rider.land
	_dots.position = from
	for i in DOTS:
		var s := (i + 1) * 0.105
		var off := speed * s + Vector3.DOWN * GRAVITY * s * s * 0.5
		var is_above := from.y + off.y > land.height_at(from.x + off.x, from.z + off.z)
		var size := (0.075 - i * 0.003) if is_above else 0.0001
		_dots.multimesh.set_instance_transform(
			i, Transform3D(Basis.from_scale(Vector3.ONE * size), off)
		)


## Laid over whatever the legs do. After the pose, before it is shown.
func _pose(delta: float) -> void:
	var is_on := (_holding >= 0.0 or _throwing >= 0.0) and rider.state == Rider.State.WALK
	_much = move_toward(_much, float(is_on), delta * (9.0 if is_on else 5.0))
	if _much <= 0.0:
		_in_hand.visible = false
		return
	var figure := body.figure
	figure.has_poles = false
	var low := 0.0  # bending down for the snow
	var twist := 0.0  # to the right, before the throw
	var goal := Vector3(0.30, 0.16, 0.13)
	if _holding >= 0.0:
		low = sin(clampf(_holding / SCOOP, 0.0, 1.0) * PI)
		twist = -0.45 * smoothstep(SCOOP * 0.6, SCOOP + 0.25, _holding)
		goal = goal.lerp(Vector3(0.18, -0.60, -0.42), smoothstep(0.0, 0.7, low))
	elif _throwing >= 0.0:
		# The body first, then the arm like a whip, and on past the target.
		var t := _throwing / THROW
		twist = lerpf(-0.55, 0.55, smoothstep(0.0, 0.55, t))
		goal = goal.lerp(Vector3(0.14, 0.34, -0.36), smoothstep(0.05, 0.33, t))
		goal = goal.lerp(Vector3(-0.14, -0.26, -0.36), smoothstep(0.33, 0.9, t))
	var m := smoothstep(0.0, 1.0, _much)
	figure.hips.origin.y -= 0.30 * low * m
	figure.hips.basis = figure.hips.basis * Basis(Vector3.RIGHT, -0.35 * low * m)
	figure.bend += Vector3(0.75 * low - 0.10 * absf(twist), twist, 0.0) * m
	figure.look = figure.look.slerp(
		Basis(Vector3.UP, twist * 0.1) * Basis(Vector3.RIGHT, 0.10 - 0.8 * low), m * 0.8
	)
	figure.solve_trunk()
	_hand = _hand.lerp(goal, 1.0 - exp(-(34.0 if _throwing >= 0.0 else 16.0) * delta))
	if _much < 0.2:
		_hand = goal
	var shoulders := figure.shoulders()
	figure.solve_limbs()
	var fist := PastimePoses.fist_of(figure, 1).origin
	figure.elbows[1] = shoulders.basis * Vector3(1.0, -0.2, 0.3)
	body.pastimes.grab(
		1, fist.lerp(shoulders * _hand, m), shoulders.basis * Vector3(-1.0, 0.0, 0.2)
	)
	fist = PastimePoses.fist_of(figure, 1).origin
	_in_hand.global_position = body.frame() * (fist + shoulders.basis * Vector3(0.0, 0.05, -0.03))
	_in_hand.visible = ((_holding > SCOOP * 0.45) or (_throwing >= 0.0 and _throwing < RELEASE))
