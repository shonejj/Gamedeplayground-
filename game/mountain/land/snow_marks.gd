class_name SnowMarks
extends SubViewport
## Remembers how the snow around the rider was pressed down and pushed aside: a picture painted
## from above that the ground shader turns into grooves and ridges. Red is depth, green is
## thrown-up snow.
## The picture wraps around, so nothing has to move when the rider does; only the strip that comes
## into reach is wiped.

const AREA := 144.0  # metres across
const LANES := 32  # different things that can leave a line at the same time

@export var rider: Rider
@export var body: RiderBody

var middle := Vector2.ZERO

var _pixels := 2048
var _brush := Control.new()
var _wipe: Array[Rect2] = []
var _quads: Array[PackedVector2Array] = []
var _inks: Array[Color] = []
var _last: Array[PackedVector2Array] = []  # left and right end of the newest mark in every lane
var _painted := Vector3i(0, 0, -1)  # strips and marks handed to the brush, and in which frame
var _is_fresh := true
var _steps := [Vector3.INF, Vector3.INF]
var _stepping_in := 0.0  # seconds until both boots are in their bindings


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		_pixels = 1024
	size = Vector2i.ONE * _pixels
	disable_3d = true
	transparent_bg = false
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var look := ShaderMaterial.new()
	look.shader = preload("res://mountain/land/snow_marks.gdshader")
	_brush.material = look
	_brush.draw.connect(_paint)
	add_child(_brush)
	_last.resize(LANES)
	var ground := rider.land.ground
	ground.set_shader_parameter("trail_map", get_texture())
	rider.landed.connect(_on_landed)
	rider.fell.connect(func(_push: Vector3) -> void: _dent(rider.position, 1.1, 0.8))


## Once per picture, and not in every movement step: slow devices take many steps per picture.
func _process(_delta: float) -> void:
	_forget_painted(Engine.get_frames_drawn())
	if not _quads.is_empty() or not _wipe.is_empty():
		_brush.queue_redraw()
		render_target_update_mode = SubViewport.UPDATE_ONCE


func _physics_process(delta: float) -> void:
	_follow(Vector2(rider.position.x, rider.position.z))
	_stepping_in = 0.3 if rider.state == Rider.State.WALK else maxf(0.0, _stepping_in - delta)
	if rider.state == Rider.State.SKATE:
		_mark_blades()
	elif rider.gear.kind != Gear.Kind.SKIS:
		_mark_gear()
	else:
		_mark_skis()
	_mark_boots()
	if rider.state == Rider.State.FALL and rider.speed() > 1.0:
		var side := rider.velocity.cross(Vector3.UP).normalized() * 0.55
		line(2, rider.position - side, rider.position + side, 0.65, 0.8)
	else:
		lift(2)


## One more piece of the line in this lane, from its left to its right edge.
func line(lane: int, left: Vector3, right: Vector3, depth: float, pushed: float) -> void:
	var ends := PackedVector2Array([Vector2(left.x, left.z), Vector2(right.x, right.z)])
	var before := _last[lane]
	if before.is_empty():
		_last[lane] = ends
		return
	var moved := maxf(before[0].distance_to(ends[0]), before[1].distance_to(ends[1]))
	if moved < 0.12:
		return
	_last[lane] = ends
	if moved < 6.0:
		_add(PackedVector2Array([before[0], before[1], ends[1], ends[0]]), depth, pushed, 0.0)


func lift(lane: int) -> void:
	if not _last[lane].is_empty():
		_last[lane] = PackedVector2Array()


## A single print. to: half its length, and its direction.
func print_at(
	at: Vector3, to: Vector3, half_width: float, depth: float, pushed: float, shape := 0.7
) -> void:
	var c := Vector2(at.x, at.z)
	var a := Vector2(to.x, to.z)
	var b := a.orthogonal().normalized() * half_width
	_add(PackedVector2Array([c - a - b, c - a + b, c + a + b, c + a - b]), depth, pushed, shape)


func _dent(at: Vector3, wide: float, depth: float) -> void:
	print_at(at, Vector3(0.0, 0.0, wide * 1.2), wide, depth, 1.0, 1.0)


func _on_landed(hard: float) -> void:
	if hard > 2.0 and rider.land.deck_at(rider.position) == null:
		_dent(rider.position, clampf(0.5 + hard * 0.07, 0.5, 1.4), clampf(hard * 0.1, 0.3, 1.0))


func _softness(at: Vector3) -> float:
	return 0.42 if rider.land.is_groomed(at) else 1.0


func _mark_skis() -> void:
	var skis := body.skis_on_snow()
	for i in 2:
		if skis.is_empty() or _stepping_in > 0.0:
			lift(i)
			continue
		var ski := skis[i]
		var way := rider.velocity
		if way.length() < 0.6:
			way = -ski.basis.z
		way = way.normalized()
		var side := way.cross(Vector3.UP).normalized()
		var along := -ski.basis.z.normalized()
		# A ski turned across its path scrapes a band as wide as it is long.
		var across := absf(along.dot(side))
		var half := maxf(0.12, AREA / _pixels * 1.8) + 0.85 * across
		var soft := _softness(ski.origin)
		var depth := lerpf(0.85, 0.45, minf(across * 1.6, 1.0)) * soft
		var pushed := (0.40 + 0.6 * minf(across * 2.0, 1.0)) * soft
		line(i, ski.origin - side * half, ski.origin + side * half, depth, pushed)


## A board draws one line: a wide shallow one when it lies flat, a narrow deep one under its
## edge, and a band when it slides across. A powder surfer ploughs a trench, a sledge has two
## runners.
func _mark_gear() -> void:
	if not body.ride.is_on_snow() or _stepping_in > 0.0:
		lift(0)
		lift(1)
		return
	var at := body.ride.in_world()
	var along := -at.basis.z.normalized()
	var way := rider.velocity.normalized() if rider.speed() > 0.6 else along
	var side := way.cross(Vector3.UP).normalized()
	var across := absf(along.dot(side))
	var soft := _softness(at.origin)
	var least := maxf(0.12, AREA / _pixels * 1.8)
	if rider.gear.kind == Gear.Kind.SLEDGE:
		var heels := 1.0 if rider.braking else 0.0
		var half := least * 0.85 + 0.12 * heels + 0.5 * across
		for i in 2:
			var runner := at.origin + side * (0.22 + 0.10 * heels) * (-1.0 if i == 0 else 1.0)
			line(
				i,
				runner - side * half,
				runner + side * half,
				0.8 * soft,
				(0.3 + 0.7 * heels) * soft
			)
		return
	var is_wide := rider.gear.kind == Gear.Kind.SURFER
	var edge := clampf(absf(body.ride.tilt) * 1.8, 0.0, 1.0)
	var flat := 0.30 if is_wide else 0.19
	var half := maxf(lerpf(flat, flat * 0.62, edge), least) + 0.72 * across
	var middle_of := at.origin + side * signf(body.ride.tilt) * edge * flat * 0.8
	var depth := lerpf(0.55, 0.95, edge) * soft * (1.0 - 0.4 * minf(across * 1.5, 1.0))
	var pushed := (0.35 + 0.45 * edge + 0.4 * minf(across * 2.0, 1.0)) * soft
	if is_wide:
		depth = minf(depth * 1.25, 1.0)
		pushed = minf(pushed * 1.5, 1.0)
	line(0, middle_of - side * half, middle_of + side * half, depth, pushed)
	lift(1)


## Thin white lines on the ice, one for each skate that stands on it.
func _mark_blades() -> void:
	for i in 2:
		var blade: Variant = body.blade_on_ice(i)
		if blade == null:
			lift(i)
			continue
		var at: Transform3D = blade
		var way := rider.velocity if rider.speed() > 0.6 else -at.basis.z
		var side := way.cross(Vector3.UP).normalized()
		var across := absf(at.basis.z.normalized().dot(side)) if rider.braking else 0.0
		var half := maxf(0.05, AREA / _pixels * 0.9) + 0.3 * across
		line(i, at.origin - side * half, at.origin + side * half, 0.30 + 0.3 * across, 0.0)


func _mark_boots() -> void:
	if rider.state != Rider.State.WALK or rider.land.deck_at(rider.position) != null:
		return
	for i in 2:
		var boot: Variant = body.boot_on_ground(i)
		if boot == null:
			_steps[i] = Vector3.INF
		elif _steps[i] == Vector3.INF:
			var at: Transform3D = boot
			_steps[i] = at.origin
			var soft := _softness(at.origin)
			print_at(at.origin, -at.basis.z.normalized() * 0.25, 0.13, 0.75 * soft, 0.55 * soft)


func _add(corners: PackedVector2Array, depth: float, pushed: float, is_print: float) -> void:
	var is_near := corners[0].distance_squared_to(middle) < AREA * AREA * 0.2
	if is_near and _quads.size() < 600:  # nothing is painted while the game is hidden
		_quads.append(corners)
		_inks.append(Color(depth, pushed, is_print))


## No picture is drawn while the window is hidden, for example. So everything stays on the list
## until it has really been drawn.
func _forget_painted(drawn: int) -> void:
	if _painted.z < 0 or drawn <= _painted.z:
		return
	_wipe = _wipe.slice(_painted.x)
	_quads = _quads.slice(_painted.y)
	_inks = _inks.slice(_painted.y)
	_painted.z = -1


## Wipes what comes into reach: it still holds the marks from the other side.
func _follow(at: Vector2) -> void:
	at = at.snapped(Vector2.ONE * 2.0)
	if at == middle and not _is_fresh:
		return
	var moved := at - middle
	var half := AREA / 2.0
	if _wipe.size() > 60:  # nothing has been drawn for long: start over
		_is_fresh = true
	if _is_fresh or maxf(absf(moved.x), absf(moved.y)) >= AREA:
		_wipe.assign([Rect2(at - Vector2.ONE * half, Vector2.ONE * AREA)])
		_painted.x = 0  # this one has not been handed over yet
		for i in LANES:
			lift(i)
	else:
		if moved.x != 0.0:
			var x := middle.x + half if moved.x > 0.0 else at.x - half
			_wipe.append(Rect2(x, at.y - half, absf(moved.x), AREA))
		if moved.y != 0.0:
			var y := middle.y + half if moved.y > 0.0 else at.y - half
			_wipe.append(Rect2(at.x - half, y, AREA, absf(moved.y)))
	_is_fresh = false
	middle = at
	rider.land.ground.set_shader_parameter("trail_area", Vector4(at.x, at.y, half, AREA / _pixels))


func _paint() -> void:
	var scale := _pixels / AREA
	for area in _wipe:
		var from := area.position.posmod(AREA)
		for x: float in [0.0, -AREA]:
			for y: float in [0.0, -AREA]:
				var there := Rect2((from + Vector2(x, y)) * scale, area.size * scale)
				_brush.draw_rect(there, Color(0.0, 0.0, 0.0, 0.0))
	var spread := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for i in _quads.size():
		var quad := _quads[i]
		var base := quad[0].posmod(AREA) - quad[0]
		# Room beside the groove for the ridges.
		var reach := maxf(quad[0].distance_to(quad[1]) * 0.32, AREA / _pixels * 2.4)
		var a := (quad[0] - quad[1]).normalized() * reach
		var b := (quad[3] - quad[2]).normalized() * reach
		var shape := PackedVector2Array([quad[0] + a, quad[1] - a, quad[2] - b, quad[3] + b])
		if _inks[i].b > 0.5:
			var ahead := (quad[3] - quad[0]).normalized() * reach
			shape[0] -= ahead
			shape[1] -= ahead
			shape[2] += ahead
			shape[3] += ahead
		var edge := reach / (quad[0].distance_to(quad[1]) + 2.0 * reach)
		var ink := Color(_inks[i].r, _inks[i].g, _inks[i].b, 0.02 + edge * 0.96)
		var inks := PackedColorArray([ink, ink, ink, ink])
		for x: float in [0.0, -AREA, AREA]:
			for y: float in [0.0, -AREA, AREA]:
				var off := base + Vector2(x, y)
				var first := quad[0] + off
				if Rect2(-4.0, -4.0, AREA + 8.0, AREA + 8.0).has_point(first):
					var there := Transform2D(0.0, Vector2.ONE * scale, 0.0, off * scale) * shape
					_brush.draw_primitive(there, inks, spread)
	_painted = Vector3i(_wipe.size(), _quads.size(), Engine.get_frames_drawn())
