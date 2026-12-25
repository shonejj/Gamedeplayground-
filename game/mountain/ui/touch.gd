class_name TouchControls
extends Control
## Everything fingers do, on phones and tablets.
##
## Left half: a stick that appears under the thumb and comes along when the thumb goes further.
## Right half: drag to look around; flick up to jump or to open the wing, and in the air sideways to
## spin or down to flip. Two fingers zoom. Big round buttons sit under the right thumb, but only
## while they do something. Any finger can press any button, so nobody has to let go of the stick.

const LEFT := 0.44  # part of the screen that belongs to the stick
const REACH := 74.0  # how far the thumb pushes the stick for full speed
const DEAD := 0.10
const FLICK := 58.0  # length of a flick
const FLICK_TIME := 0.20  # seconds
const FLICK_SPEED := 520.0  # faster than this it may become a flick, slower it looks around
const INK := Color(0.10, 0.18, 0.31)
const PAPER := Color(0.97, 0.985, 1.0)
const FINGER := 34.0  # a small button can still be hit this far from its middle
## When there is something to do with a button. The others are always there.
const USEFUL := {
	"trick": [Rider.State.SKI, Rider.State.AIR, Rider.State.GLIDE, Rider.State.SKATE],
	"tuck":
	[Rider.State.SKI, Rider.State.AIR, Rider.State.GLIDE, Rider.State.SKATE, Rider.State.RIDE],
}

@export var rider: Rider
@export var camera: RiderCamera
@export var hud: Hud


class Knob:
	var action: String
	var from_corner: Vector2  # of the middle, from the bottom right corner, or the top right one
	var radius: float
	var at := Vector2.ZERO
	var finger := -1
	var seen := 1.0  # goes away while it is of no use


class Look:
	var from: Vector2
	var at: Vector2
	var waits := Vector2.ZERO  # moved, but it may still become a flick
	var since := 0.0


var _knobs: Array[Knob] = []
var _stick_finger := -1
var _stick_since := 0.0
var _stick_from := Vector2.ZERO
var _base := Vector2.ZERO
var _tip := Vector2.ZERO
var _seen := 0.0  # how clearly the stick is drawn
var _looks := {}  # finger: Look
var _pressing := {}  # finger: a button of the Hud
var _apart := 0.0
var _time := 0.0
var _safe := Rect2()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for plan: Array in [
		["jump", Vector2(-98, -98), 58.0],
		["trick", Vector2(-222, -78), 43.0],
		["tuck", Vector2(-78, -222), 43.0],
		["map", Vector2(-126, 48), 26.0],
		["pause", Vector2(-50, 48), 26.0],
	]:
		var knob := Knob.new()
		knob.action = plan[0]
		knob.from_corner = plan[1]
		knob.radius = plan[2]
		_knobs.append(knob)
	get_viewport().size_changed.connect(_arrange)
	visibility_changed.connect(_let_go)
	_arrange()


## Keep clear of round corners, camera holes and the line at the bottom of iPhones.
func _arrange() -> void:
	_safe = Page.safe_area(get_viewport())
	for knob in _knobs:
		var corner := Vector2(
			_safe.end.x, _safe.end.y if knob.from_corner.y < 0.0 else _safe.position.y
		)
		knob.at = corner + knob.from_corner
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	for finger: int in _looks:
		# Not a flick after all: catch up with the finger.
		var look: Look = _looks[finger]
		if look.waits != Vector2.ZERO and _time - look.since > FLICK_TIME:
			camera.look(look.waits)
			look.waits = Vector2.ZERO
	for knob in _knobs:
		knob.seen = move_toward(knob.seen, 1.0 if _is_useful(knob) else 0.0, delta * 5.0)
	var clear := 1.0 if _stick_finger >= 0 else 0.0
	_seen = move_toward(_seen, clear, delta * 5.0)
	queue_redraw()


func _is_useful(knob: Knob) -> bool:
	return knob.finger >= 0 or knob.action not in USEFUL or rider.state in USEFUL[knob.action]


func _input(event: InputEvent) -> void:
	# Buttons on the picture first: the engine only gives them to the first finger.
	if event is not InputEventScreenTouch or not is_visible_in_tree():
		return
	var touch: InputEventScreenTouch = event
	if touch.pressed:
		var button := hud.offers.button_at(touch.position)
		if button:
			_pressing[touch.index] = button
			get_viewport().set_input_as_handled()
	elif touch.index in _pressing:
		var button: Button = _pressing[touch.index]
		if hud.offers.button_at(touch.position) == button and not touch.canceled:
			button.pressed.emit()
		_pressing.erase(touch.index)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_put_down(event.index, event.position)
		else:
			_lift(event.index, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)


func _put_down(finger: int, at: Vector2) -> void:
	for knob in _knobs:
		if _is_useful(knob) and knob.at.distance_to(at) < maxf(knob.radius * 1.18, FINGER):
			if knob.finger < 0:
				knob.finger = finger
				_press(knob, true)
			return
	if at.x < size.x * LEFT and _stick_finger < 0:
		_stick_finger = finger
		_stick_since = _time
		_stick_from = at
		_base = at
		_tip = at
		return
	var look := Look.new()
	look.from = at
	look.at = at
	look.since = _time
	_looks[finger] = look
	if _looks.size() == 1 and _stick_finger >= 0 and _time - _stick_since < 0.3:
		# Two thumbs at the same moment, one on each side: that is a zoom as well.
		if _tip.distance_to(_stick_from) < 14.0:
			var other := Look.new()
			other.from = _tip
			other.at = _tip
			other.since = _time - 1.0
			_looks[_stick_finger] = other
			_drop_stick()
	_apart = _distance()
	camera.hold(true)


func _drag(finger: int, at: Vector2, by: Vector2) -> void:
	if finger == _stick_finger:
		_tip = at
		var off := _tip - _base
		if off.length() > REACH:
			_base = _tip - off.limit_length(REACH)
		_push_stick()
	elif finger in _looks:
		var look: Look = _looks[finger]
		look.at = at
		if _looks.size() >= 2:
			var now := _distance()
			if now > 20.0 and _apart > 20.0:
				camera.zoom_by(_apart / now)
			_apart = now
			return
		var age := _time - look.since
		var is_quick := at.distance_to(look.from) > FLICK_SPEED * maxf(age, 0.03)
		if age < FLICK_TIME and is_quick:
			look.waits += by
		else:
			camera.look(by + look.waits)
			look.waits = Vector2.ZERO


func _lift(finger: int, is_cancelled: bool) -> void:
	for knob in _knobs:
		if knob.finger == finger:
			knob.finger = -1
			_press(knob, false)
	if finger == _stick_finger:
		_drop_stick()
	if finger in _looks:
		var look: Look = _looks[finger]
		_looks.erase(finger)
		var is_quick := _time - look.since < FLICK_TIME + 0.05
		var way := look.at - look.from
		if is_quick and way.length() > FLICK and _looks.is_empty() and not is_cancelled:
			_flick(way, look.waits)
		_apart = _distance()
		if _looks.is_empty():
			camera.hold(false)


func _flick(way: Vector2, waits: Vector2) -> void:
	var is_upright := absf(way.y) > absf(way.x) * 1.3
	if is_upright and way.y < 0.0:
		_tap("jump")
	elif rider.state == Rider.State.AIR:
		rider.whirl(way)
	elif rider.state == Rider.State.GLIDE and is_upright:
		_tap("jump")  # fold the wing
	else:
		camera.look(waits)


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)


func _press(knob: Knob, on: bool) -> void:
	if knob.action in ["map", "pause"]:
		if on:
			var event := InputEventAction.new()
			event.action = knob.action
			event.pressed = true
			Input.parse_input_event(event)
			event = event.duplicate()
			event.pressed = false
			Input.parse_input_event(event)
			knob.finger = -1
	elif on:
		Input.action_press(knob.action)
	else:
		Input.action_release(knob.action)


func _push_stick() -> void:
	var off := (_tip - _base) / REACH
	var hard := clampf((off.length() - DEAD) / (1.0 - DEAD), 0.0, 1.0)
	var push := off.normalized() * hard
	for pair: Array in [
		["move_left", -push.x], ["move_right", push.x], ["move_up", -push.y], ["move_down", push.y]
	]:
		if pair[1] > 0.001:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _drop_stick() -> void:
	_stick_finger = -1
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)


## A menu came up, or the player took the keyboard: nothing may stay pressed.
func _let_go() -> void:
	if is_visible_in_tree():
		return
	for knob in _knobs:
		if knob.finger >= 0:
			knob.finger = -1
			_press(knob, false)
	if _stick_finger >= 0:
		_drop_stick()
	_looks.clear()
	_pressing.clear()
	camera.hold(false)


func _distance() -> float:
	if _looks.size() < 2:
		return 0.0
	var both := _looks.values()
	return (both[0] as Look).at.distance_to((both[1] as Look).at)


func _draw() -> void:
	# At rest only a faint ring shows where the stick may be.
	var home := Vector2(_safe.position.x + 132.0, _safe.end.y - 132.0)
	var base := _base if _stick_finger >= 0 else home
	var tip := _tip if _stick_finger >= 0 else home
	var strength := lerpf(0.5, 0.85, _seen)
	Icons.paint(self, "disc", base, (REACH + 14.0) * 2.0, Color(INK, 0.34 * strength))
	Icons.paint(self, "ring", base, (REACH + 14.0) * 2.0, Color(1, 1, 1, 0.8 * strength))
	Icons.paint(self, "disc", tip, 62.0, Color(PAPER, 0.95 * strength))
	for knob in _knobs:
		if knob.seen <= 0.01:
			continue
		var is_held := knob.finger >= 0
		var wide := knob.radius * 2.0 * (1.08 if is_held else lerpf(0.8, 1.0, knob.seen))
		var ground := Color(PAPER, 0.95) if is_held else Color(INK, 0.40 * knob.seen)
		var ink := INK if is_held else Color(1, 1, 1, 0.92 * knob.seen)
		Icons.paint(self, "disc", knob.at, wide, ground)
		Icons.paint(self, "ring", knob.at, wide, Color(1, 1, 1, 0.55 * knob.seen))
		Icons.paint(self, knob.action, knob.at, wide * 0.52, ink)
