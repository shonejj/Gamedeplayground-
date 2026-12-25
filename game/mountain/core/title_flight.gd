class_name TitleFlight
extends Camera3D
## The view behind the title: slow flights around one flag after the other, to show how big it all
## is. The first one is where the player goes on, so that starting is a flight down to them,
## without a cut.

const LASTS := 24.0  # seconds for each flight
const HALF_AWAY := 1.6  # seconds of snow light between two of them
const DOWN := 2.8  # seconds from the title to the player
const AWAY := 175.0  # metres from the flag
const HIGH := 46.0  # above the ground
const VIEW := 46.0  # degrees from top to bottom
const TURN := 0.30  # radians around the flag in one flight
const WAYS := 20  # directions to choose from

var land: Land

var _veil := Veil.new()
var _from := Transform3D()
var _time := 0.0
var _to: RiderCamera
var _flags: Array[String] = []
var _now := 0
var _at := Vector3.ZERO
var _way := 0.0  # where the camera stands, seen from the flag
var _high := 0.0
var _is_leaving := false


func _ready() -> void:
	set_process(false)
	_veil.layer = 2  # behind the menu
	_veil.time = HALF_AWAY / 2.0
	add_child(_veil)


## Flies around until lead_to() is called. first: the flag where the player stands.
func begin(first: String, like: Camera3D) -> void:
	near = like.near
	far = like.far
	fov = VIEW
	_flags = [first]
	for flag: Dictionary in Land.places.flags:
		if flag.id != first:
			_flags.append(flag.id)
	_choose(first)
	make_current()
	set_process(true)
	_process(0.0)


## Down to the player: the view goes over into the other camera, wherever that is by then.
func lead_to(camera: RiderCamera) -> void:
	if not is_current():
		return
	_to = camera
	_from = global_transform
	camera.from_title = false
	camera.closeness = 0.0
	var way := camera.create_tween().tween_property(camera, "closeness", 1.0, DOWN)
	way.set_trans(Tween.TRANS_SINE)
	var is_close := _at.distance_to(camera.rider.position) < AWAY
	if _is_leaving or not is_close:
		# Too far to fly there: it comes out of the snow light, high above the player.
		_veil.cover()
		_veil.lift()
		_end()


func _end() -> void:
	_to.make_current()
	set_process(false)


func is_on() -> bool:
	return is_current()


func _process(delta: float) -> void:
	_time += minf(delta, 0.1)
	if _to:
		var close := smoothstep(0.0, 1.0, _to.closeness)
		global_transform = _from.interpolate_with(_to.global_transform, close)
		fov = lerpf(VIEW, _to.fov, close)
		if close >= 1.0:
			_end()
		return
	var part := _time / LASTS
	var turn := _way + (part - 0.5) * TURN
	var away := AWAY * lerpf(1.12, 0.88, part)
	var eye := _at + Vector3(sin(turn) * away, 0.0, cos(turn) * away)
	eye.y = _high + 16.0 * (1.0 - part)
	look_at_from_position(eye, _at + Vector3(0.0, 9.0, 0.0))
	if _time > LASTS - HALF_AWAY / 2.0 and not _is_leaving:
		_next()


func _next() -> void:
	_is_leaving = true
	await _veil.behind(
		func() -> void:
			if _to:
				return
			_now = (_now + 1) % _flags.size()
			_choose(_flags[_now])
			land.refresh(global_position)
	)
	_is_leaving = false


func _choose(id: String) -> void:
	for flag: Dictionary in Land.places.flags:
		if flag.id == id:
			_at = Land.vec(flag.p)
	var sun := Vector2(Land.places.to_sun[0], Land.places.to_sun[2]).normalized()
	var best := -INF
	for i in WAYS:
		var way := TAU * i / WAYS
		var worth := _worth(way, sun)
		if worth > best:
			best = worth
			_way = way
	_high = _ground_along(_way) + HIGH
	_time = 0.0


## The highest ground under the whole flight, so the camera never has to dodge.
func _ground_along(way: float) -> float:
	var top := _at.y - 30.0
	for i in 7:
		var turn := way + (i / 6.0 - 0.5) * TURN
		for away: float in [0.7, 0.85, 1.0, 1.12]:
			var spot := _at + Vector3(sin(turn), 0.0, cos(turn)) * AWAY * away
			top = maxf(top, land.height_at(spot.x, spot.z))
	return top


## How good the view of the flag is from there: low above the ground, a long way to see behind it,
## high mountains there, and the sun from the side.
func _worth(way: float, sun: Vector2) -> float:
	var to_eye := Vector3(sin(way), 0.0, cos(way))
	var worth := -absf(_ground_along(way) + HIGH - _at.y - 30.0) * 0.012
	worth -= absf(Vector2(to_eye.x, to_eye.z).dot(sun) - 0.25) * 0.7
	var steepest := -1.0
	for step in range(1, 9):
		var spot := _at - to_eye * step * 110.0
		if absf(spot.x) > Land.HALF or absf(spot.z) > Land.HALF:
			break
		var up := (land.height_at(spot.x, spot.z) - _at.y - 20.0) / (AWAY + step * 110.0)
		steepest = maxf(steepest, up)
	# A wall right behind the flag hides the rest of the world.
	return worth - maxf(steepest - 0.28, 0.0) * 5.0 + clampf(steepest, -0.5, 0.28) * 0.5
