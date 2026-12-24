class_name RiderCamera
extends Camera3D
## Follows the rider from above and behind, with the valley ahead always in view. Turns slowly to
## show where you are heading, and never sinks into the mountain.

const PITCH := 27.0
const NEAR_BY := 24.0  # distance on foot
const SKIING := 29.0
const GLIDING := 40.0
## The view behind the title, down the valley: x, metres above the ground, z.
const TITLE_FROM := Vector3(-95.0, 45.0, -430.0)
const TITLE_AT := Vector3(28.0, 2.0, -280.0)

@export var rider: Rider

var yaw := PI
var zoom := 1.0
## 0: far away. 1: normal play.
var closeness := 1.0
## Whether the far end of the flight in is the title view, or simply high above the player.
var from_title := false

var _pitch := deg_to_rad(PITCH)
var _distance := NEAR_BY
var _focus := Vector3.ZERO
var _aim := Vector3.ZERO
var _hands_off := 0.0  # seconds before the view turns by itself again
var _turning := 0.0
var _drifting := 0.0


func _ready() -> void:
	fov = 52.0
	near = 1.0
	far = 9000.0


## From the title down to the player, wherever that is.
func fly_in() -> void:
	from_title = rider.position.distance_to(_title_view().origin) < 500.0
	closeness = 0.0
	create_tween().tween_property(self, "closeness", 1.0, 2.6).set_trans(Tween.TRANS_SINE)


func snap() -> void:
	from_title = false
	yaw = rider.heading
	rider.view_yaw = yaw
	_focus = rider.position
	_distance = NEAR_BY
	_place(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw -= event.relative.x * 0.006
		_hands_off = 3.0
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(zoom * 0.92, 0.55)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(zoom * 1.08, 1.9)
	elif event is InputEventMagnifyGesture:
		zoom = clampf(zoom / event.factor, 0.55, 1.9)


func _process(delta: float) -> void:
	var turn := Input.get_axis("camera_right", "camera_left")
	if turn != 0.0:
		_hands_off = 3.0
	_turning = lerpf(_turning, turn * 1.9, 1.0 - exp(-8.0 * delta))
	yaw += _turning * delta
	_hands_off -= delta
	_drifting += delta
	if _hands_off <= 0.0:
		_follow_direction(delta)
	_place(1.0 - exp(-3.2 * delta))
	# Right on the stick is right on screen, also while the view still flies in.
	rider.view_yaw = atan2(basis.z.x, basis.z.z) if closeness < 1.0 else yaw


func _follow_direction(delta: float) -> void:
	var flat := Vector2(rider.velocity.x, rider.velocity.z)
	if rider.state == Rider.State.WALK or rider.state == Rider.State.WAIT or flat.length() < 5.0:
		return
	var goal := atan2(-flat.x, -flat.y)
	var off := wrapf(goal - yaw, -PI, PI)
	# Do not swing right round when the rider skis towards the viewer for a moment.
	var rate := 0.75 * smoothstep(0.12, 0.7, absf(off)) * clampf(flat.length() / 14.0, 0.3, 1.0)
	yaw += clampf(off, -1.0, 1.0) * rate * delta


func _place(ease_in: float) -> void:
	var away := SKIING
	match rider.state:
		Rider.State.WALK, Rider.State.WAIT:
			away = NEAR_BY
		Rider.State.GLIDE:
			away = GLIDING
		Rider.State.RIDE:
			away = 40.0
		Rider.State.AIR:
			away = maxf(_distance, SKIING)
	away += clampf(rider.speed() - 12.0, 0.0, 20.0) * 0.35
	_distance = lerpf(_distance, away, ease_in * 0.5)
	# Look a little ahead, and at the ground rather than at a high jump.
	var ahead := Vector3(rider.velocity.x, 0.0, rider.velocity.z).limit_length(24.0) * 0.38
	var goal := rider.visible_position + ahead + Vector3.UP * 1.2
	if rider.state == Rider.State.GLIDE or rider.state == Rider.State.RIDE:
		goal.y -= minf(rider.height * 0.18, 9.0)
	_focus = goal if ease_in >= 1.0 else _focus.lerp(goal, ease_in)
	_focus.y = lerpf(_focus.y, goal.y, ease_in)

	# Lean over more when the ground falls away in front, so the slope stays visible.
	var into := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var land := rider.land
	var from := _focus + into * 14.0
	var to := _focus - into * 14.0
	var deck := land.deck_at(rider.position)
	var fall := (
		0.0
		if deck and deck.is_bridge
		else atan2(land.height_at(to.x, to.z) - land.height_at(from.x, from.z), 28.0)
	)
	var steep := deg_to_rad(PITCH) + clampf(fall * 0.55, -0.16, 0.30)
	_pitch = lerpf(_pitch, steep, ease_in * 0.45)

	var wide := lerpf(170.0, _distance * zoom, smoothstep(0.0, 1.0, closeness))
	var tilt := lerpf(deg_to_rad(27.0), _pitch, smoothstep(0.0, 1.0, closeness))
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt)
	var spot := _focus + look.z * wide
	# Stay above whatever is under or just in front of the camera.
	var clear := -INF
	for t: float in [1.0, 0.85, 0.7, 0.5]:
		var p := _focus + look.z * wide * t
		clear = maxf(clear, land.height_at(p.x, p.z) + 5.0 * t - (p.y - spot.y) / t)
	spot.y = maxf(spot.y, clear)
	position = spot
	# Aim past the rider, along the slope: more view, less ground.
	var past := into * wide * 0.30
	past.y = -tan(clampf(fall, -0.5, 0.6)) * wide * 0.20
	if rider.state == Rider.State.GLIDE:
		past = into * wide * 0.10 + Vector3.UP * 3.5
	_aim = past if ease_in >= 1.0 else _aim.lerp(past, ease_in * 0.5)
	look_at(_focus + _aim * smoothstep(0.0, 1.0, closeness), Vector3.UP)
	if from_title and closeness < 1.0:
		transform = _title_view().interpolate_with(transform, smoothstep(0.0, 1.0, closeness))


func _title_view() -> Transform3D:
	var side := sin(_drifting * 0.09) * Vector3(9.0, 0.0, -9.0)
	var from := TITLE_FROM + side
	var at := TITLE_AT + side * 0.4
	from.y += rider.land.height_at(TITLE_FROM.x, TITLE_FROM.z)
	at.y += rider.land.height_at(TITLE_AT.x, TITLE_AT.z)
	return Transform3D(Basis.IDENTITY, from).looking_at(at)
