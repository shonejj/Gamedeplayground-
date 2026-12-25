class_name ControlsPage
extends VBoxContainer
## What every key, button and finger does, in pictures. It opens with the device in use.

const NAMES: Array[String] = ["Keyboard", "Controller", "Touch"]
const LESSONS: Array[Array] = [
	["move", "Move"],
	["look", "Look around"],
	["jump", "Jump, open the wing"],
	["tuck", "Go faster, dive"],
	["trick", "Drift, tricks in the air"],
	["interact", "Do something here"],
	["map", "Map"],
	["pause", "Pause"],
]

var _tabs := HBoxContainer.new()
var _grid := GridContainer.new()
var _shown := Keys.device


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	_tabs.add_theme_constant_override("separation", 10)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_tabs)
	for i in NAMES.size():
		if i == Keys.Device.TOUCH and not DisplayServer.is_touchscreen_available():
			continue
		if i == Keys.Device.KEYBOARD and OS.has_feature("mobile"):
			continue
		var tab := Button.new()
		tab.text = NAMES[i]
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(170.0, 60.0)
		tab.pressed.connect(_show.bind(i))
		tab.focus_entered.connect(_show.bind(i))
		tab.set_meta("device", i)
		_tabs.add_child(tab)
	_grid.add_theme_constant_override("h_separation", 44)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	add_child(_grid)
	get_viewport().size_changed.connect(_arrange)
	_arrange()
	_show(_shown)


func focus_here() -> void:
	for tab: Button in _tabs.get_children():
		if tab.get_meta("device") == _shown:
			tab.grab_focus()


func _arrange() -> void:
	_grid.columns = 2 if get_viewport_rect().size.x > 940.0 else 1


func _show(which: Keys.Device) -> void:
	_shown = which
	for tab: Button in _tabs.get_children():
		tab.set_pressed_no_signal(tab.get_meta("device") == which)
	for old in _grid.get_children():
		_grid.remove_child(old)
		old.queue_free()
	for lesson: Array in LESSONS:
		_grid.add_child(_line(lesson[0], lesson[1], which))


func _line(action: String, text: String, which: Keys.Device) -> Control:
	var line := HBoxContainer.new()
	line.custom_minimum_size = Vector2(340.0, 56.0)
	line.add_theme_constant_override("separation", 20)
	var place := CenterContainer.new()
	place.custom_minimum_size.x = 92.0
	line.add_child(place)
	if which == Keys.Device.TOUCH or action in ["move", "look"]:
		place.add_child(HandSign.new(action, which))
	else:
		place.add_child(KeyCap.new(action, which))
	var words := Label.new()
	words.text = text
	line.add_child(words)
	return line
