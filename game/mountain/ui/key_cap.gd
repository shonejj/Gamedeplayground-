class_name KeyCap
extends Control
## A small picture of the key or button for an action, for the device in use. On a touch screen
## there is none, and it takes no room.

const HIGH := 30.0
const INK := Color("1d2f52")
const PAPER := Color(1.0, 1.0, 1.0, 0.95)
const SIGNS := ["cross", "circle", "square", "triangle"]
const ARROWS := {"left": PI, "right": 0.0, "up": -PI / 2.0, "down": PI / 2.0}

var action := "":
	set(value):
		if action != value:
			action = value
			refresh()

var _text := ""
var _is_round := false
var _device := -1  # the one in use, unless it is for a certain one


func _init(for_action := "", device := -1) -> void:
	_device = device
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	action = for_action


func _ready() -> void:
	refresh()


## Call it when the player may have changed to another device.
func refresh() -> void:
	var device := (_device if _device >= 0 else int(Keys.device)) as Keys.Device
	var text := Keys.of(action, device)
	var is_round := text in SIGNS or text.length() == 1 and device == Keys.Device.PAD
	if text == _text and is_round == _is_round and custom_minimum_size.y > 0.0:
		return
	_text = text
	_is_round = is_round
	visible = text != ""
	var wide := HIGH
	if not _is_round and text not in ARROWS and text.length() > 1:
		wide = maxf(HIGH, _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 18.0)
	custom_minimum_size = Vector2(wide, HIGH)
	queue_redraw()


func _font() -> Font:
	return get_theme_default_font()


func _draw() -> void:
	if _text == "":
		return
	var middle := size / 2.0
	if _is_round:
		draw_circle(middle, HIGH / 2.0, PAPER, true, -1.0, true)
	else:
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER
		box.set_corner_radius_all(8)
		box.border_width_bottom = 3
		box.border_color = Color("b9c8e0")
		draw_style_box(box, Rect2(Vector2(0.0, middle.y - HIGH / 2.0), Vector2(size.x, HIGH)))
		middle.y -= 1.0
	if _text in SIGNS:
		_draw_sign(middle)
	elif _text in ARROWS:
		var way := Vector2.from_angle(ARROWS[_text])
		var side := way.orthogonal() * 6.0
		draw_colored_polygon(
			[middle + way * 6.0, middle - way * 4.0 + side, middle - way * 4.0 - side], INK
		)
	elif _text in ["minus", "plus"]:
		draw_line(middle - Vector2(6, 0), middle + Vector2(6, 0), INK, 3.0)
		if _text == "plus":
			draw_line(middle - Vector2(0, 6), middle + Vector2(0, 6), INK, 3.0)
	else:
		var font := _font()
		var wide := font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var low := (font.get_ascent(17) - font.get_descent(17)) / 2.0
		draw_string(
			font, middle + Vector2(-wide / 2.0, low), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK
		)


func _draw_sign(middle: Vector2) -> void:
	match _text:
		"cross":
			for way: Vector2 in [Vector2(5, 5), Vector2(5, -5)]:
				draw_line(middle - way, middle + way, Color("3d63b5"), 2.6, true)
		"circle":
			draw_arc(middle, 6.0, 0.0, TAU, 24, Color("cf4a4f"), 2.6, true)
		"square":
			draw_rect(Rect2(middle - Vector2(5, 5), Vector2(10, 10)), Color("b04a8c"), false, 2.6)
		"triangle":
			var top := middle + Vector2(0, -7)
			var ends := PackedVector2Array(
				[top, middle + Vector2(6.5, 4.5), middle + Vector2(-6.5, 4.5), top]
			)
			draw_polyline(ends, Color("2f8f76"), 2.6, true)
