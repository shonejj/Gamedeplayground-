class_name Quality
extends Node
## Keeps the game smooth: when pictures take too long or come unevenly, it first draws a little less
## sharply, which nobody sees, and only then gives up some beauty, step by step. When there is time
## to spare it takes back what it gave up, slowly. A machine that cannot do 60 pictures a second
## gets an even 30: that looks smoother than a mixture of both. The player may also choose.

## All in parts of the time a picture should take.
const SLOW := 1.4  # longer than this is too slow
const VERY_SLOW := 2.2  # then a little less sharpness will not do
const FAST := 1.06
const ROOM := 0.6  # only try more when the game itself is done after this part

const FULL_PACE := 1.0 / 60.0
const HALF_PACE := 1.0 / 30.0
const HOPELESS := 1.0 / 14.0  # seconds: straight to the simplest picture
const LATE := 0.1  # more than this part of the pictures late looks like stutter
const EVEN := 0.02
const SMOOTH := 0.0185  # seconds: so many pictures a second are enough for smooth movement
const SLOWEST := 0.045  # never make it slower than this to keep it even
const LAST := 3
const OWN_CARD := 2  # RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, a name browsers do not know
const CALM := 5  # so many good spells of two seconds before trying more
const PATIENT := 60  # and at most so many, when trying more went wrong before
const SOFTEST := 0.75  # how much less sharp a level may get before the next one
const SHARPER := 0.0834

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
var _sharp := 1.0
var _aim := FULL_PACE  # seconds from one picture to the next
var _patience := CALM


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
		Journey.settings.quality = -1  # after trouble the game knows better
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
	elif pace.x > _aim * SLOW or _uneven >= 2:
		_calm = 0
		_do_less(pace)
	elif pace.x < _aim * FAST and pace.z < EVEN and _work() < _aim * ROOM:
		_calm += 1
		if _calm >= _patience:
			_do_more()
	else:
		_calm = 0


func _do_less(pace: Vector3) -> void:
	_patience = mini(_patience * 2, PATIENT)
	if level >= LAST - 1 and _aim < HALF_PACE and pace.z < EVEN and pace.x < HALF_PACE * FAST:
		# An even 30 already. Many phones do that to save power, and nothing would make it faster.
		_aim = HALF_PACE
	elif _sharp > SOFTEST and pace.x < _aim * VERY_SLOW and _work() < _aim:
		_sharp = maxf(_sharp - SHARPER, SOFTEST)
		_uneven = 0
		_skip = 3
		_fit()
	elif level < LAST and not _is_chosen():
		_best = maxi(_best, level + 1)
		_sharp = 1.0
		_go_to(LAST if pace.x > HOPELESS else level + 1)
	else:
		_even_out(pace)


func _do_more() -> void:
	_calm = 0
	if _sharp < 1.0:
		_sharp = minf(_sharp + SHARPER, 1.0)
		_skip = 3
		_fit()
	elif level > _best and not _is_chosen():
		_sharp = SOFTEST
		_go_to(level - 1)


## Seconds the game itself needs for a picture, without the graphics card. Only browsers tell:
## elsewhere the wait for the screen is part of it.
func _work() -> float:
	return Performance.get_monitor(Performance.TIME_PROCESS) if OS.has_feature("web") else 0.0


func _is_chosen() -> bool:
	return int(Journey.settings.quality) >= 0


## Even the simplest picture does not keep up with the screen: half as many pictures, but evenly.
## With twice the time for each there may be room for the shadows again.
func _even_out(pace: Vector3) -> void:
	_uneven = 0
	if _aim >= HALF_PACE or pace.y * 2.0 > SLOWEST:
		return
	if not Page.take_every(2):
		Engine.max_fps = roundi(0.5 / pace.y)
	_aim = HALF_PACE
	_best = mini(_best, LAST - 1)
	_patience = CALM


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
	if _is_chosen():
		# Phones stop a page that takes too much memory, so there the richest one is not on offer.
		level = clampi(int(Journey.settings.quality), maxi(_first_guess() - 1, 0), LAST)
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
	get_viewport().scaling_3d_scale = clampf(LINES[level] * _sharp / maxf(lines, 1.0), 0.25, 1.0)
