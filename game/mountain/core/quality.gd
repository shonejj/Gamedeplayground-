class_name Quality
extends Node
## Keeps the game smooth: when frames take too long, it gives up a little beauty, step by step.

## How long a frame may take on average, in seconds.
const SLOW := 1.0 / 42.0
## Shadows and sharpness only go when it is worse than this. Many phones run at 30 to save power.
const TOO_SLOW := 1.0 / 26.0
const VERY_SLOW := 1.0 / 14.0
const LAST := 3

@export var blur: ColorRect
@export var weather: Weather
@export var scenery: Scenery

var level := 0

var _since := 0
var _frames := -3  # the first frames after loading do not count


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		level = 1
	if Page.wanted_level() >= 0:
		level = Page.wanted_level()
	apply()
	get_window().size_changed.connect(apply)


func _process(_delta: float) -> void:
	# The real clock: Godot reports at most 0.13 s per frame, however long it took.
	if level == LAST or not get_window().has_focus():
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
	if frame > (TOO_SLOW if level == LAST - 1 else SLOW):
		level = LAST if frame > VERY_SLOW else level + 1
		_frames = -3
		apply()


func apply() -> void:
	var view := get_viewport()
	view.msaa_3d = [
		Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED
	][level]
	# Phone screens have far more pixels than a picture this size needs.
	var lines := minf(get_window().size.x, get_window().size.y)
	var most: float = [2200.0, 1000.0, 720.0, 420.0][level]
	view.scaling_3d_scale = clampf(most / maxf(lines, 1.0), 0.25, 1.0)
	blur.visible = Journey.settings.blur and level < 2
	weather.set_rich(level < 2)
	weather.set_shadows(level < 3)
	scenery.set_rich(level < 3)
