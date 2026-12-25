class_name HandSign
extends Control
## A small moving picture of what a hand does: push the stick or the letter keys, draw over the
## screen, flick upwards, or press one of the round buttons.

const WHITE := Color(1.0, 1.0, 1.0, 0.95)
const FAINT := Color(1.0, 1.0, 1.0, 0.35)
const SIZE := Vector2(46.0, 46.0)
const KEY := 23.0

var _what := ""
var _device: Keys.Device
var _keys: Array[String] = []
var _time := 0.0


func _init(what := "", device := Keys.device) -> void:
	_what = what
	_device = device
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size_flags_vertical = SIZE_SHRINK_CENTER


func _ready() -> void:
	if _what == "move" and _device == Keys.Device.KEYBOARD:
		for action: String in ["move_up", "move_left", "move_down", "move_right"]:
			_keys.append(Keys.of(action, _device))
		custom_minimum_size = Vector2(KEY * 3.0 + 6.0, KEY * 2.0 + 3.0)


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var middle := size / 2.0
	if _what not in ["move", "look", "flick"]:
		var push := 1.0 - 0.10 * smoothstep(0.6, 1.0, sin(_time * 3.0))
		Icons.paint(self, "ring", middle, SIZE.x * push, WHITE)
		Icons.paint(self, _what, middle, SIZE.x * 0.56 * push, WHITE)
	elif not _keys.is_empty():
		_draw_keys()
	elif _what == "move" or _what == "look" and _device == Keys.Device.PAD:
		draw_circle(middle, 20.0, FAINT, false, 2.0, true)
		var out := Vector2(sin(_time * 1.7), -cos(_time * 1.1)) * 9.0
		draw_circle(middle + out, 9.5, WHITE, true, -1.0, true)
	elif _what == "look" and _device == Keys.Device.KEYBOARD:
		_draw_mouse(middle)
	else:
		# A finger on its way, with a trail behind it.
		var part := fposmod(_time * (0.9 if _what == "look" else 1.3), 1.4)
		var way := smoothstep(0.0, 1.0, part)
		var clear := 1.0 - smoothstep(1.0, 1.3, part)
		var from := middle + (Vector2(-15, 0) if _what == "look" else Vector2(0, 15))
		var at := from.lerp(middle * 2.0 - from, way)
		draw_line(from, at, Color(WHITE, 0.4 * clear), 7.0, true)
		draw_circle(at, 8.0, Color(WHITE, clear), true, -1.0, true)


## A mouse with one button held down, moving to and fro.
func _draw_mouse(middle: Vector2) -> void:
	var at := middle + Vector2(sin(_time * 2.0) * 7.0, 0.0)
	var body := StyleBoxFlat.new()
	body.bg_color = FAINT
	body.border_color = WHITE
	body.set_border_width_all(2)
	body.set_corner_radius_all(12)
	draw_style_box(body, Rect2(at - Vector2(12.0, 18.0), Vector2(24.0, 36.0)))
	draw_circle(at + Vector2(-5.5, -8.0), 4.5, WHITE, true, -1.0, true)


func _draw_keys() -> void:
	var font := get_theme_default_font()
	var pushed := int(_time * 1.4) % 4
	for i in 4:
		var place := (
			Vector2(KEY + 3.0, 0.0) if i == 0 else Vector2((i - 1) * (KEY + 3.0), KEY + 3.0)
		)
		var box := Rect2(place, Vector2.ONE * KEY).grow(-0.5)
		draw_style_box(_cap(i == pushed), box)
		var wide := font.get_string_size(_keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var ink := KeyCap.INK if i == pushed else WHITE
		draw_string(
			font,
			place + Vector2((KEY - wide) / 2.0, KEY * 0.72),
			_keys[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			ink
		)


func _cap(is_pushed: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = WHITE if is_pushed else Color(1.0, 1.0, 1.0, 0.18)
	box.set_corner_radius_all(6)
	return box
