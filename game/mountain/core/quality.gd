class_name Quality
extends Node
## Keeps the game smooth: when pictures take too long or come unevenly, it gives up a little beauty,
## step by step. When there is time to spare it tries to be more beautiful, once.

## How long a frame may take on average, in seconds.
const SLOW := 1.0 / 42.0
## Shadows and sharpness only go when it is worse than this. Many phones run at 30 to save power.
const TOO_SLOW := 1.0 / 26.0
const VERY_SLOW := 1.0 / 14.0
const FAST := 1.0 / 57.0
const LATE := 0.1  # more than this part of the pictures late looks like stutter
const SMOOTH := 0.0185  # seconds: so many pictures a second are enough for smooth movement
const SLOWEST := 0.045  # never make it slower than this to keep it even
const LAST := 3
const OWN_CARD := 2  # RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, a name browsers do not know
const CALM := 5  # so many good spells of two seconds before trying more

## For each level: how many lines the picture has (phone screens have far more than a picture this
## size needs), how fine the ground is, up to where trees have branches (all of them, half of them),
## up to where people are drawn well, how far shadows go, and how smooth edges are.
const LINES: Array[float] = [2200.0, 1080.0, 720.0, 480.0]
const GROUND: Array[float] = [1.0, 0.65, 0.42, 0.28]
const BRANCHES: Array[Vector2] = [
	Vector2(48.0, 105.0), Vector2(34.0, 84.0), Vector2(22.0, 60.0), Vector2(14.0, 44.0)
]
const PEOPLE: Array[float] = [70.0, 50.0, 36.0, 24.0]
const SHADOWS: Array[float] = [1.0, 0.8, 0.6, 0.0]
const EDGES: Array[Viewport.MSAA] = [
	Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED
]

@export var blur: ColorRect
@export var weather: Weather
@export var scenery: Scenery
@export var land: Land
@export var forest: Forest
@export var crowd: Crowd

var level := 0

var _since := 0
var _last := 0
var _spans := PackedFloat32Array()  # seconds from one picture to the next
var _skip := 3  # the first pictures after loading do not count
var _uneven := 0  # so many spells of two seconds in a row with too many late pictures
var _calm := 0
var _best := 0  # never go above this level again


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)  # loading is slow everywhere and says nothing, see mountain.gd
	level = _first_guess()
	_best = level if OS.has_feature("web") else 0
	# What turned out to be right last time saves a rough start.
	if Journey.look.get("device") == _device():
		level = clampi(int(Journey.look.get("level", level)), _best, LAST)
	if Page.wanted_level() >= 0:
		level = Page.wanted_level()
		_best = level
	apply()
	get_window().size_changed.connect(_fit)


## Where to start. In a browser this is also the richest picture to try, because of the memory: when
## it is too much, the browser stops the game.
func _first_guess() -> int:
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return 2
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return 1
	return 0 if int(RenderingServer.get_video_adapter_type()) == OWN_CARD else 1


func _device() -> String:
	return RenderingServer.get_video_adapter_name()


func _process(_delta: float) -> void:
	# The real clock: Godot reports at most 0.13 s per frame, however long it took.
	var now := Time.get_ticks_usec()
	if _skip > 0 or not get_window().has_focus():
		_skip = maxi(_skip - 1, 0) if get_window().has_focus() else 3
		_spans.clear()
		_since = now
	else:
		_spans.append((now - _last) / 1e6)
	_last = now
	if now - _since < 2000000 or _spans.size() < 3:
		return
	_judge(pace_of(_spans))
	_spans.clear()
	_since = now


## How the pictures came: the average time between two of them, the usual one, and how many of them
## (0 to 1) came late. Late ones are what looks like stutter, even when the average is fine.
static func pace_of(spans: PackedFloat32Array) -> Vector3:
	var sorted := spans.duplicate()
	sorted.sort()
	var usual := sorted[sorted.size() / 8]
	var total := 0.0
	var late := 0
	for span in sorted:
		total += span
		late += int(span > usual * 1.5)
	return Vector3(total / sorted.size(), usual, float(late) / sorted.size())


func _judge(pace: Vector3) -> void:
	_uneven = _uneven + 1 if pace.z > LATE else 0
	if _uneven >= 2 and pace.y * 2.0 < SMOOTH and Page.take_every(2):
		# A screen with 120 pictures a second: an even 60 looks smoother than a mixture of both.
		_uneven = 0
	elif level == LAST:
		if _uneven >= 3:
			_even_out(pace)
	elif pace.x > (TOO_SLOW if level == LAST - 1 else SLOW) or _uneven >= 2:
		_best = maxi(_best, level + 1)
		_go_to(LAST if pace.x > VERY_SLOW else level + 1)
	elif pace.x < FAST and pace.z < 0.02 and level > _best:
		_calm += 1
		if _calm >= CALM:
			_go_to(level - 1)
	else:
		_calm = 0


## Even the simplest picture does not keep up with the screen: half as many pictures, but evenly.
func _even_out(pace: Vector3) -> void:
	_uneven = 0
	if pace.y * 2.0 > SLOWEST:
		return
	if not Page.take_every(2):
		Engine.max_fps = roundi(0.5 / pace.y)


func has_shadows() -> bool:
	return SHADOWS[level] > 0.0


func _go_to(next: int) -> void:
	set_process(false)
	await WarmUp.prepare(self, SHADOWS[next] > 0.0, weather.environment)
	set_process(true)
	level = next
	_calm = 0
	_uneven = 0
	_skip = 3
	apply()
	Journey.look = {"device": _device(), "level": level}
	Journey.save()


func apply() -> void:
	_fit()
	Page.tell_level(level)
	get_viewport().msaa_3d = EDGES[level]
	blur.visible = Journey.settings.blur and level < 2
	weather.set_rich(level < 2)
	weather.set_shadows(SHADOWS[level])
	# Beyond the real shadows, those of the woods are painted on the snow.
	land.ground.set_shader_parameter("near_shadows", maxf(weather.shadow_reach(), 1.0))
	scenery.set_level(level)
	land.reach = GROUND[level]
	forest.set_ranges(BRANCHES[level].y, BRANCHES[level].x)
	forest.set_own_shade(not has_shadows())
	crowd.set_near(PEOPLE[level])


func _fit() -> void:
	var lines := minf(get_window().size.x, get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(LINES[level] / maxf(lines, 1.0), 0.25, 1.0)
