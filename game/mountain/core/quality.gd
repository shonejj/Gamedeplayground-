class_name Quality
extends Node
## Keeps the game smooth: when frames take too long, it gives up a little beauty, step by step. When
## there is time to spare it tries to be more beautiful, once.

## How long a frame may take on average, in seconds.
const SLOW := 1.0 / 42.0
## Shadows and sharpness only go when it is worse than this. Many phones run at 30 to save power.
const TOO_SLOW := 1.0 / 26.0
const VERY_SLOW := 1.0 / 14.0
const FAST := 1.0 / 57.0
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
var _frames := -3  # the first frames after loading do not count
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
	if not get_window().has_focus():
		_frames = -3
		return
	_frames += 1
	if _frames <= 0:
		_since = Time.get_ticks_msec()
		return
	var seconds := (Time.get_ticks_msec() - _since) / 1000.0
	if seconds < 2.0 or _frames < 3:
		return
	var frame := seconds / _frames
	_since = Time.get_ticks_msec()
	_frames = 0
	if level < LAST and frame > (TOO_SLOW if level == LAST - 1 else SLOW):
		_best = maxi(_best, level + 1)
		_go_to(LAST if frame > VERY_SLOW else level + 1)
	elif frame < FAST and level > _best:
		_calm += 1
		if _calm >= CALM:
			_go_to(level - 1)
	else:
		_calm = 0


func has_shadows() -> bool:
	return SHADOWS[level] > 0.0


func _go_to(next: int) -> void:
	set_process(false)
	await WarmUp.prepare(self, SHADOWS[next] > 0.0, weather.environment)
	set_process(true)
	level = next
	_calm = 0
	_frames = -3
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
	crowd.set_near(PEOPLE[level])


func _fit() -> void:
	var lines := minf(get_window().size.x, get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(LINES[level] / maxf(lines, 1.0), 0.25, 1.0)
