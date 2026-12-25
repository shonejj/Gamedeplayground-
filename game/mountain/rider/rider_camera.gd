class_name RiderCamera
extends Camera3D
## Follows the rider from above and behind, with the valley ahead always in view. It turns slowly
## to where the run leads, never with every single turn, and leaves the choice to the player for a
## while whenever they look around by themselves.

const PITCH := 27.0
const NEAR_BY := 23.0  # distance on foot
const SKIING := 27.0
const GLIDING := 33.0
const RIDING := 38.0
const CLIMBING := 28.0
const SMALL_SCREEN := 0.82  # closer on phones, where everything is smaller
const VIEW := 52.0
const LOOK := 0.0052  # radians for each point a finger or the mouse moves
const PAD_LOOK := 2.2  # radians per second with a stick
const CIRCLES := Vector2(0.7, 1.5)  # on skates, only bigger changes turn the view
const TILT := Vector2(-0.30, 0.62)  # how far the player can tilt the view, in radians
const ZOOM := Vector2(0.5, 1.9)
## The view behind the title, down the valley: x, metres above the ground, z.
const TITLE_FROM := Vector3(-95.0, 45.0, -430.0)
const TITLE_AT := Vector3(28.0, 2.0, -280.0)

@export var rider: Rider

var yaw := PI
var zoom := 1.0
var tilt := 0.0
## 0: far away. 1: normal play.
var closeness := 1.0
## Whether the far end of the flight in is the title view, or simply high above the player.
var from_title := false
## Somebody else who frames the picture for a while, see repose.gd. Called after every move.
var guest := Callable()

var _hands_off := 0.0  # seconds before the view turns by itself again
var _is_held := false  # a finger rests on the picture
var _spin := Vector2.ZERO  # how fast the player turns the view, radians per second
var _turning := 0.0
var _beside_wall := 1.0  # which side of a climber the view is on
var _way := Vector2.ZERO  # where the rider is going, without the single turns
var _walked := 0.0
var _asked := NAN  # a direction to turn to once
var _before := Rider.State.WALK
var _time := 0.0

var _ahead_x := Chase.new()
var _ahead_z := Chase.new()
var _high := Chase.new()
var _distance := Chase.new(NEAR_BY)
var _pitch := Chase.new(deg_to_rad(PITCH))
var _clear := Chase.new()
var _slope := Chase.new()
var _roll := Chase.new()
var _wide := Chase.new(VIEW)
var _near_zoom := Chase.new(1.0)


func _ready() -> void:
	fov = VIEW
	near = 1.0
	far = 9000.0


## From the title down to the player, wherever that is.
func fly_in() -> void:
	from_title = rider.position.distance_to(_title_view().origin) < 500.0
	closeness = 0.0
	create_tween().tween_property(self, "closeness", 1.0, 2.6).set_trans(Tween.TRANS_SINE)


## Be at the right place at once, without flying there.
func snap() -> void:
	from_title = false
	yaw = rider.heading
	rider.view_yaw = yaw
	_turning = 0.0
	_spin = Vector2.ZERO
	_hands_off = 0.0
	_asked = NAN
	_way = Vector2.ZERO
	_place(100.0)


## The player looks around: how far a finger or the mouse has moved.
func look(by: Vector2) -> void:
	yaw -= by.x * LOOK
	tilt = clampf(tilt + by.y * LOOK * 0.7, TILT.x, TILT.y)
	var step := maxf(get_process_delta_time(), 0.004)
	_spin = _spin.lerp(Vector2(-by.x, 0.0) * LOOK / step, 0.35).limit_length(4.0)
	_asked = NAN
	_hands_off = 3.0


## A finger is on the picture: the view stays where it is.
func hold(on: bool) -> void:
	_is_held = on


func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, ZOOM.x, ZOOM.y)


## Turn to a direction once, unless the player looks somewhere else.
func turn_to(where: float) -> void:
	_asked = where


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_LEFT):
			look(event.relative)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_by(0.92)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_by(1.08)
		elif event.button_index != MOUSE_BUTTON_MIDDLE:
			hold(event.pressed)
	elif event is InputEventMagnifyGesture:
		zoom_by(1.0 / event.factor)
	elif event is InputEventPanGesture:
		look(event.delta * -14.0)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_time += delta
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	stick.x += Input.get_axis("camera_left", "camera_right")
	if stick != Vector2.ZERO:
		_hands_off = 2.5
		_asked = NAN
		tilt = clampf(tilt + stick.y * 1.0 * delta, TILT.x, TILT.y)
		_spin = _spin.lerp(Vector2(-stick.x * PAD_LOOK, 0.0), 1.0 - exp(-9.0 * delta))
	elif _is_held:
		_spin *= exp(-14.0 * delta)
	else:
		_spin *= exp(-5.0 * delta)
	if not _is_held:
		yaw += _spin.x * delta
		_hands_off -= delta
	_follow_direction(delta)
	_place(delta)
	if guest.is_valid():
		guest.call(delta)
	# Right on the stick is right on screen, also while the view still flies in.
	rider.view_yaw = atan2(basis.z.x, basis.z.z) if closeness < 1.0 else yaw


func _follow_direction(delta: float) -> void:
	var state := rider.state
	if _before == Rider.State.RIDE and state != _before and rider.height < 5.0:
		turn_to(rider.heading)
	_before = state
	if not rider.climbing:
		_beside_wall = 1.0 if wrapf(yaw - rider.heading, -PI, PI) > 0.0 else -1.0
	var flat := Vector2(rider.velocity.x, rider.velocity.z)
	# Linked turns go left and right; what counts is where they lead.
	var patience := 0.4 if state == Rider.State.GLIDE else 0.9
	_way = _way.lerp(flat, 1.0 - exp(-delta / patience))
	_walked = _walked + delta if state == Rider.State.WALK and flat.length() > 2.0 else 0.0
	var want := 0.0
	if _hands_off <= 0.0 and not _is_held:
		var goal := yaw
		var quick := 1.6
		var most := 1.1
		var calm := Vector2(0.10, 0.45)  # small differences are left alone
		match state:
			Rider.State.SKI, Rider.State.AIR:
				if _way.length() > 4.0:
					goal = atan2(-_way.x, -_way.y)
				if rider.on_skates:
					quick = 0.7
					most = 0.6
					calm = CIRCLES
			Rider.State.SKATE:
				# Round and round it goes. The view follows late and slowly, or it would spin along.
				if _way.length() > 3.0:
					goal = atan2(-_way.x, -_way.y)
				quick = 0.7
				most = 0.6
				calm = CIRCLES
			Rider.State.GLIDE:
				goal = atan2(-_way.x, -_way.y) if _way.length() > 3.0 else rider.heading
				quick = 2.6
				most = 1.7
				calm = Vector2(-1.0, 0.0)
			Rider.State.RIDE:
				# A little from the side, slowly wandering, to enjoy the view.
				goal = rider.heading + 0.55 + sin(_time * 0.12) * 0.35
				quick = 0.7
				most = 0.6
			Rider.State.WALK:
				if rider.afoot.ascent.mode != Ascent.Mode.NONE:
					# A little from the side, so you see the body, the wall and how deep it goes.
					goal = rider.heading + 0.55 * _beside_wall
					quick = 1.1
					most = 0.9
					calm = Vector2(0.10, 0.5)
				elif _walked > 1.2:
					goal = rider.heading
					quick = 0.5
					most = 0.5
					calm = Vector2(0.5, 1.2)
		if not is_nan(_asked):
			goal = _asked
			quick = 2.4
			most = 2.4
			calm = Vector2(-1.0, 0.0)
			if absf(wrapf(goal - yaw, -PI, PI)) < 0.05:
				_asked = NAN
		var off := wrapf(goal - yaw, -PI, PI)
		want = clampf(off * quick, -most, most) * smoothstep(calm.x, calm.y, absf(off))
	_turning = lerpf(_turning, want, 1.0 - exp(-4.5 * delta))
	yaw = wrapf(yaw + _turning * delta, -PI, PI)


func _place(delta: float) -> void:
	var state := rider.state
	var speed := rider.speed()
	var away := SKIING
	match state:
		Rider.State.WALK, Rider.State.WAIT, Rider.State.SKATE:
			away = NEAR_BY
		Rider.State.GLIDE:
			away = GLIDING
		Rider.State.RIDE:
			away = RIDING
	if rider.climbing:
		away = CLIMBING
	if state != Rider.State.RIDE:
		away += clampf(speed - 12.0, 0.0, 20.0) * 0.30
	_distance.step(away, 1.1, delta)
	var small := SMALL_SCREEN if Keys.device == Keys.Device.TOUCH else 1.0
	_near_zoom.step(zoom * small, 0.18, delta)
	# The rider keeps the same place in the picture, which only drifts a little with the speed.
	var lead := Vector2(rider.velocity.x, rider.velocity.z).limit_length(26.0)
	lead *= 0.18 if state == Rider.State.RIDE else 0.36
	var here := rider.visible_position
	var focus := Vector3(
		here.x + _ahead_x.step(lead.x, 0.55, delta),
		0.0,
		here.z + _ahead_z.step(lead.y, 0.55, delta)
	)
	var above := 1.2
	if state == Rider.State.GLIDE or state == Rider.State.RIDE:
		above -= minf(rider.height * 0.12, 6.0)
	focus.y = _high.step(here.y + above + rider.velocity.y * 0.12, 0.22, delta)

	# Lean over more when the ground falls away in front, so the slope stays visible.
	var into := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var land := rider.land
	var from := focus + into * 16.0
	var to := focus - into * 12.0
	var fall := atan2(land.height_at(to.x, to.z) - land.height_at(from.x, from.z), 28.0)
	var deck := land.deck_at(rider.position)
	if deck and deck.is_bridge:
		fall = 0.0
	_slope.step(clampf(fall, -0.5, 0.6), 0.9, delta)
	var steep := deg_to_rad(PITCH) + clampf(_slope.at * 0.55, -0.16, 0.30)
	if state == Rider.State.GLIDE:
		steep -= 0.06
	_pitch.step(clampf(steep + tilt, 0.10, 1.30), 0.35, delta)

	var close := smoothstep(0.0, 1.0, closeness)
	var wide := lerpf(170.0, _distance.at * _near_zoom.at, close)
	var turned := lerpf(deg_to_rad(27.0), _pitch.at, close)
	var look_from := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -turned)
	var spot := focus + look_from.z * wide
	# Stay above whatever is under or just in front of the camera: up quickly, down slowly.
	var clear := 0.0
	for t: float in [1.12, 1.0, 0.85, 0.7, 0.5]:
		var p := focus + look_from.z * wide * t
		clear = maxf(clear, (land.height_at(p.x, p.z) + 4.5 * t - p.y) / t)
	_clear.step(clear, 0.14 if clear > _clear.at else 1.0, delta)
	spot.y += maxf(_clear.at, 0.0)
	# Never inside the mountain, however fast it comes.
	spot.y = maxf(spot.y, land.height_at(spot.x, spot.z) + 2.0)
	position = spot
	# Aim past the rider, along the slope: more view, less ground.
	var past := into * wide * 0.26
	past.y = -tan(_slope.at) * wide * 0.18
	if state == Rider.State.GLIDE:
		past.y += 2.0
	look_at(focus + past * close, Vector3.UP)
	var tips := rider.bank * (0.10 if state == Rider.State.GLIDE else 0.035)
	rotate_object_local(Vector3.BACK, -_roll.step(tips * close, 0.35, delta))
	fov = _wide.step(VIEW + clampf(speed - 13.0, 0.0, 18.0) * 0.40, 0.8, delta)
	if from_title and closeness < 1.0:
		transform = _title_view().interpolate_with(transform, close)


func _title_view() -> Transform3D:
	var side := sin(_time * 0.09) * Vector3(9.0, 0.0, -9.0)
	var from := TITLE_FROM + side
	var at := TITLE_AT + side * 0.4
	from.y += rider.land.height_at(TITLE_FROM.x, TITLE_FROM.z)
	at.y += rider.land.height_at(TITLE_AT.x, TITLE_AT.z)
	return Transform3D(Basis.IDENTITY, from).looking_at(at)
