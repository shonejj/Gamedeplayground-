class_name Page
extends Node
## The screen or web page around the game: which part of it is safe to use, and whether a phone
## browser draws the game sideways.
##
## iPhone browsers cannot be turned to landscape by a page. There the page (web/page.html) draws
## the game sideways, and this node turns the places of fingers and the mouse to match. It must
## see every event before anybody else, so it adds itself at the very end of the tree.

static var is_turned := false
static var _insets := Vector4.ZERO  # left, top, right and bottom, as parts of the screen

var _is_busy := false
var _on_change: JavaScriptObject  # kept here, or the browser could not call it any more


static func attach(tree: SceneTree) -> void:
	if tree.root.has_node("Page"):
		return
	var page := Page.new()
	page.name = "Page"
	page.process_mode = PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(page)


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
	JavaScriptBridge.eval("window.gameTell && window.gameTell()", true)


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
