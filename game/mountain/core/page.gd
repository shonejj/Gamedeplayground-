class_name Page
extends Node
## The screen or web page around the game: which part of it is safe to use, and whether a phone
## browser draws the game sideways.
##
## iPhone browsers cannot be turned to landscape by a page. There the page (web/page.html) draws
## the game sideways, and this node turns the places of fingers and the mouse to match. It must
## see every event before anybody else, so it adds itself at the very end of the tree.

const WIDE := Vector2(1280.0, 720.0)  # so big is everything thought to be drawn, see fit()
const UPRIGHT := Vector2(640.0, 900.0)
const PHONE := 1.3  # this much bigger on something held in the hands
const TABLET := 1.12

static var is_turned := false
## A phone or a tablet, where fingers need bigger buttons.
static var is_handheld := OS.has_feature("mobile")
## tools/web_test.cjs wants to know where the player is.
static var is_watched := false
static var _next_tell := 0
static var _insets := Vector4.ZERO  # left, top, right and bottom, as parts of the screen

static var _left := Callable()

var _is_busy := false
var _on_leave: JavaScriptObject
var _on_change: JavaScriptObject  # kept here, or the browser could not call it any more


static func attach(tree: SceneTree) -> void:
	if tree.root.has_node("Page"):
		return
	if OS.has_feature("web"):
		is_handheld = bool(JavaScriptBridge.eval("window.gameHandheld === true", true))
		is_watched = bool(JavaScriptBridge.eval("window.gameWatched === true", true))
	Keys.teach_menus()
	fit(tree.root)
	tree.root.size_changed.connect(fit.bind(tree.root))
	var page := Page.new()
	page.name = "Page"
	page.process_mode = PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(page)


## How big everything is written and drawn: the same on all wide screens, bigger on phones, and by
## the width in upright windows. web/page.html does the same for its opening picture.
static func fit(window: Window) -> void:
	if not is_instance_valid(window):
		return
	var size := Vector2(window.size)
	var base := UPRIGHT if size.x < size.y * 1.1 else WIDE
	if is_handheld:
		base /= PHONE if maxf(size.x, size.y) > minf(size.x, size.y) * 1.5 else TABLET
	if window.content_scale_size != Vector2i(base):
		window.content_scale_size = Vector2i(base)


## How big the name of the game is written, and how far from the top. The same as in web/page.html.
static func name_place(screen: Vector2) -> Vector2i:
	if screen.x < screen.y * 1.1:
		return Vector2i(84, 58)
	return Vector2i(92, 28) if screen.y < 640.0 else Vector2i(112, 58)


## The part of the screen without round corners, camera holes and the line at the bottom.
static func safe_area(view: Viewport) -> Rect2:
	var whole := view.get_visible_rect().size
	if OS.has_feature("mobile"):
		var window := Rect2(Vector2.ZERO, view.get_window().size)
		var inside := Rect2(DisplayServer.get_display_safe_area()).intersection(window)
		if inside.has_area():
			var k := whole / window.size
			return Rect2(inside.position * k, inside.size * k)
	var from := Vector2(_insets.x, _insets.y) * whole
	return Rect2(from, whole - from - Vector2(_insets.z, _insets.w) * whole)


## How rich a picture the page asks for, see Quality.level. After trouble it is a simpler one.
## -1: no wish.
static func wanted_level() -> int:
	if not OS.has_feature("web"):
		return -1
	var wish: Variant = JavaScriptBridge.eval("window.gameLook", true)
	return -1 if wish == null else int(wish)


## In a browser: draw only every second picture of the screen, but evenly. True when that is new.
static func take_every(nth: int) -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("window.gameEvery(%d)" % nth, true))


## Can this device show the game on the whole screen, and does it not do so by itself?
static func can_fill() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("window.gameCanFill === true", true))
	return OS.has_feature("pc")


## Calls this when the page is no longer seen. Phones do not say so in any other way.
static func on_left(call: Callable) -> void:
	_left = call


static func is_full() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("!!document.fullscreenElement", true))
	return DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN


## To the whole screen or back. Browsers only allow it right after a tap.
static func fill() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameFullscreen()", true)
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if is_full() else DisplayServer.WINDOW_MODE_FULLSCREEN
	)


## The page remembers where the player is, in case the browser stops the game. Every now and then.
static func tell_place(at: Vector3) -> void:
	if not OS.has_feature("web") or Time.get_ticks_msec() < _next_tell:
		return
	_next_tell = Time.get_ticks_msec() + (0 if is_watched else 1500)
	JavaScriptBridge.eval("window.gamePlace = [%f, %f, %f]" % [at.x, at.y, at.z], true)


## Where the player was when the browser stopped the game a moment ago, or INF.
static func place_before_trouble() -> Vector3:
	if not OS.has_feature("web"):
		return Vector3.INF
	var at: Variant = JavaScriptBridge.eval("window.gameBack ? window.gameBack.join() : null", true)
	var parts := str(at).split_floats(",")
	if at == null or parts.size() != 3:
		return Vector3.INF
	return Vector3(parts[0], parts[1], parts[2])


## How rich the picture is, see Quality.level.
static func tell_level(level: int) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameLevel = %d" % level, true)


## How far getting ready is after the download, from 0 to 1.
static func show_progress(part: float) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameProgress && window.gameProgress(%.2f)" % part, true)


## Notes when a part of the start was done, for tools/web_measure.cjs and `--verbose`.
static func mark(what: String) -> void:
	if is_watched:
		JavaScriptBridge.eval("performance.mark('%s')" % what, true)
	print_verbose("START %5d ms  %s" % [Time.get_ticks_msec(), what])


## Takes the loading picture away.
static func show_game() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameReady && window.gameReady()", true)


func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_on_change = JavaScriptBridge.create_callback(_read)
	var window := JavaScriptBridge.get_interface("window")
	window.gameChanged = _on_change
	_on_leave = JavaScriptBridge.create_callback(_leave)
	window.gameLeft = _on_leave
	JavaScriptBridge.eval("window.gameTell && window.gameTell()", true)


func _leave(_nothing: Array) -> void:
	if _left.is_valid():
		_left.call()


## Called by the page: is it turned, and the four insets.
func _read(news: Array) -> void:
	if news.size() < 5:
		return
	is_turned = bool(news[0])
	_insets = Vector4(news[1], news[2], news[3], news[4])
	get_viewport().size_changed.emit()


func _input(event: InputEvent) -> void:
	if _is_busy or not is_turned or not (event is InputEventMouse or _is_finger(event)):
		return
	_is_busy = true
	var view := get_viewport()
	view.push_input(event.xformed_by(turn(view.get_visible_rect().size)), true)
	view.set_input_as_handled()
	_is_busy = false


func _is_finger(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag


## Fingers come measured on the upright page: how far across as x, how far down as y. On the
## picture lying on its side, down the page is to the right, and across the page is upwards.
static func turn(screen: Vector2) -> Transform2D:
	return Transform2D(
		Vector2(0.0, -screen.y / screen.x),
		Vector2(screen.x / screen.y, 0.0),
		Vector2(0.0, screen.y)
	)
