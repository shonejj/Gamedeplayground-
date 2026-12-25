class_name Sheet
extends PanelContainer
## A page of the menu that lies over it: a way back, a title, and whatever it is about. When it does
## not fit on a small screen, the part below the title moves under the finger.

signal closed

const LONGEST := 0.94  # part of the screen it may take
const RING := 5

var _back := Button.new()
var _title := Label.new()
var _room := ScrollContainer.new()
var _frame := MarginContainer.new()  # so that the ring around the chosen button is not cut off
var _tween: Tween
var _paper: StyleBox


func _init() -> void:
	theme_type_variation = &"Sheet"
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	_back.theme_type_variation = &"Row"
	_back.icon = Icons.of("back")
	_back.expand_icon = true
	_back.custom_minimum_size = Vector2(66.0, 60.0)
	_back.tooltip_text = "Back"
	_back.pressed.connect(close)
	top.add_child(_back)
	_title.add_theme_font_size_override("font_size", 32)
	top.add_child(_title)
	_room.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_room.follow_focus = true
	_room.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_room)
	_frame.size_flags_horizontal = SIZE_EXPAND_FILL
	for side: String in ["left", "top", "right", "bottom"]:
		_frame.add_theme_constant_override("margin_" + side, RING)
	_room.add_child(_frame)


## Shows a page. The page may have focus_here(), which puts the keyboard where it makes sense.
func open(title: String, content: Control) -> void:
	for old in _frame.get_children():
		_frame.remove_child(old)
		old.queue_free()
	_title.text = title
	_frame.add_child(content)
	content.minimum_size_changed.connect(arrange)
	visible = true
	arrange.call_deferred()
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	if Keys.device == Keys.Device.TOUCH:
		return
	if content.has_method("focus_here"):
		content.call("focus_here")
	else:
		_back.grab_focus()


func page() -> Control:
	return _frame.get_child(0) if visible and _frame.get_child_count() > 0 else null


func first_button() -> Button:
	return _back


func close() -> void:
	if not visible:
		return
	Sfx.play("tap")
	visible = false
	closed.emit()


## In the middle of what can be used of the screen, and never bigger than that.
func arrange() -> void:
	if page() == null:
		return
	var safe := Page.safe_area(get_viewport())
	var side := 16.0 if safe.size.x < Menu.NARROW else 34.0
	if _paper == null:
		_paper = get_theme_stylebox("panel").duplicate()
		add_theme_stylebox_override("panel", _paper)
	_paper.content_margin_left = side
	_paper.content_margin_right = side
	var most := safe.size * LONGEST - Vector2(side * 2.0, 54.0 + 60.0 + 16.0)
	var needs := _frame.get_combined_minimum_size()
	_room.custom_minimum_size = Vector2(minf(needs.x, most.x), minf(needs.y, most.y))
	reset_size()
	position = (safe.position + (safe.size - size) / 2.0).round()
