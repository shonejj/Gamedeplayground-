class_name GearPage
extends VBoxContainer
## What to ride down on, and the colour of the wing. More colours come with more flags.

signal changed

const WINGS: Array[String] = ["Sky", "Sunset", "Berry"]
## Flags needed for each wing colour.
const WING_FLAGS: Array[int] = [0, 4, 8]
const PAINT: Array[Color] = [Color("6f9cf2"), Color("f59a3c"), Color("ef5a5e")]
const PICKER := "res://mountain/ui/gear_picker.gd"

var _picker: Control
var _wings: Array[Button] = []


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	if ResourceLoader.exists(PICKER):
		_picker = (load(PICKER) as GDScript).new()
		_picker.connect("picked", changed.emit)
		add_child(_picker)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for i in WINGS.size():
		var button := Button.new()
		button.theme_type_variation = &"Row"
		var is_narrow := get_viewport_rect().size.x < Menu.NARROW
		button.custom_minimum_size = Vector2(136.0 if is_narrow else 176.0, 66.0)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		button.pressed.connect(_take.bind(i))
		row.add_child(button)
		_wings.append(button)
	refresh()


func focus_here() -> void:
	if _picker and _picker.has_method("focus_here"):
		_picker.call("focus_here")
	else:
		_wings[int(Journey.settings.wing)].grab_focus()


func refresh() -> void:
	for i in _wings.size():
		var is_open := Journey.flags.size() >= WING_FLAGS[i]
		var is_mine := int(Journey.settings.wing) == i
		_wings[i].text = WINGS[i] if is_open else "%d flags" % WING_FLAGS[i]
		_wings[i].icon = Icons.of("jump" if is_open else "lock")
		for kind: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			_wings[i].add_theme_color_override(kind, PAINT[i] if is_open else Color(1, 1, 1, 0.6))
		_wings[i].add_theme_color_override("icon_focus_color", PAINT[i])
		_wings[i].remove_theme_stylebox_override("normal")
		if is_mine:
			_wings[i].add_theme_stylebox_override("normal", get_theme_stylebox("hover", "Row"))


func _take(which: int) -> void:
	Sfx.play("tap")
	if Journey.flags.size() < WING_FLAGS[which]:
		return
	Journey.settings.wing = which
	changed.emit()
	refresh()
