class_name Sheet
extends PanelContainer
## A page of the menu that lies over it: a way back, a title, and whatever it is about. When it does
## not fit on a small screen, the part below the title moves under the finger.

signal closed

const LONGEST := 0.94  # part of the screen it may take

var _back := Button.new()
var _title := Label.new()
var _room := ScrollContainer.new()
var _tween: Tween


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
	_back.custom_minimum_size = Vector2(62.0, 54.0)
	_back.tooltip_text = "Back"
	_back.pressed.connect(close)
	top.add_child(_back)
	_title.add_theme_font_size_override("font_size", 32)
	top.add_child(_title)
	_room.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_room.follow_focus = true
	_room.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_room)


## Shows a page. The page may have focus_here(), which puts the keyboard where it makes sense.
func open(title: String, page: Control) -> void:
	for old in _room.get_children():
		_room.remove_child(old)
		old.queue_free()
	_title.text = title
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	_room.add_child(page)
	page.minimum_size_changed.connect(arrange)
	visible = true
	arrange.call_deferred()
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	if Keys.device == Keys.Device.TOUCH:
		return
	if page.has_method("focus_here"):
		page.call("focus_here")
	else:
		_back.grab_focus()


func page() -> Control:
	return _room.get_child(0) if visible and _room.get_child_count() > 0 else null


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
	var content := page()
	if content == null:
		return
	var safe := Page.safe_area(get_viewport())
	var most := safe.size * LONGEST - Vector2(68.0, 54.0 + 54.0 + 16.0)
	var needs := content.get_combined_minimum_size()
	_room.custom_minimum_size = Vector2(minf(needs.x, most.x), minf(needs.y, most.y))
	reset_size()
	position = (safe.position + (safe.size - size) / 2.0).round()
