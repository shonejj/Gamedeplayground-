class_name Menu
extends CanvasLayer
## Title screen and pause menu.

signal started
signal restarted
signal map_wanted
signal gear_wanted
signal rescue_wanted
signal settings_changed

const WINGS: Array[String] = ["Dawn", "Sunset", "Glacier"]
## Flags needed for each wing colour.
const WING_FLAGS: Array[int] = [0, 4, 8]
const FINGER := Vector2(330.0, 82.0)  # buttons on phones: 44 points high on the smallest ones

var on_title := true

var _title := VBoxContainer.new()
var _box := GridContainer.new()
var _shade := ColorRect.new()
var _go := Button.new()
var _gear := Button.new()
var _wing := Button.new()
var _sound := Button.new()
var _music := Button.new()
var _blur := Button.new()
var _map := Button.new()
var _back := Button.new()
var _fill := Button.new()
var _again := Button.new()
var _sure := false

@onready var _root: Control = $Root


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_shade.color = Color(0.10, 0.17, 0.30, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_shade)
	var name_label := Label.new()
	name_label.text = "Powderwing"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 104)
	name_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.22, 0.40, 0.45))
	name_label.add_theme_constant_override("shadow_offset_y", 4)
	name_label.add_theme_constant_override("shadow_outline_size", 22)
	_title.add_child(name_label)
	_root.add_child(_title)
	_title.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 84
	)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.add_theme_constant_override("v_separation", 10)
	_box.add_theme_constant_override("h_separation", 14)
	_root.add_child(_box)
	for pair: Array in [
		[_go, _on_go],
		[_map, _on_map],
		[_back, _on_back],
		[_gear, gear_wanted.emit],
		[_wing, _on_wing],
		[_sound, _toggle.bind("sound")],
		[_music, _toggle.bind("music")],
		[_blur, _toggle.bind("blur")],
		[_fill, _on_fill],
		[_again, _on_again],
	]:
		var button: Button = pair[0]
		button.pressed.connect(pair[1])
		button.focus_entered.connect(
			func() -> void:
				button.add_theme_stylebox_override("normal", button.get_theme_stylebox("hover"))
		)
		button.focus_exited.connect(func() -> void: button.remove_theme_stylebox_override("normal"))
		_box.add_child(button)
	_map.text = "Map"
	_back.text = "Back to the last flag"
	_fill.text = "Full screen"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not on_title:
		if visible:
			close()
		elif not get_tree().paused:
			open()
		get_viewport().set_input_as_handled()


func show_title() -> void:
	on_title = true
	visible = true
	refresh()


func open() -> void:
	visible = true
	get_tree().paused = true
	_sure = false
	refresh()


func close() -> void:
	visible = false
	get_tree().paused = false
	Journey.save()


func refresh() -> void:
	if not visible:
		return
	_title.visible = on_title
	_shade.color.a = 0.0 if on_title else 0.42
	for button: Button in [_map, _back, _wing, _sound, _music, _blur]:
		button.visible = not on_title
	_fill.visible = not on_title and Page.can_fill()
	_again.visible = not on_title or not Journey.flags.is_empty()
	_go.text = "Continue" if not on_title or not Journey.flags.is_empty() else "Start"
	_gear.text = Gear.of(Journey.settings.gear).title
	_wing.text = "Wing: %s" % WINGS[Journey.settings.wing]
	_sound.text = "Sounds: %s" % _on_off("sound")
	_music.text = "Music: %s" % _on_off("music")
	_blur.text = "Soft edges: %s" % _on_off("blur")
	_again.text = "Really start over?" if _sure else "Start over"
	var touch := Keys.device == Keys.Device.TOUCH
	for button: Button in _box.get_children():
		button.custom_minimum_size = FINGER if touch else Vector2(270.0, 0.0)
	_box.columns = 2 if touch and not on_title else 1
	_box.reset_size()
	_box.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM if on_title else Control.PRESET_CENTER
	)
	if on_title:
		_box.position.y -= 70.0
	if not touch:
		_go.grab_focus()


func _on_off(setting: String) -> String:
	return "on" if Journey.settings[setting] else "off"


func _on_go() -> void:
	Sfx.play("tap")
	go()


func go() -> void:
	if on_title:
		on_title = false
		visible = false
		started.emit()
	else:
		close()


func _on_map() -> void:
	close()
	map_wanted.emit()


func _on_back() -> void:
	Sfx.play("tap")
	close()
	rescue_wanted.emit()


func _on_fill() -> void:
	Sfx.play("tap")
	Page.fill()


func _on_wing() -> void:
	var next: int = (int(Journey.settings.wing) + 1) % WINGS.size()
	while Journey.flags.size() < WING_FLAGS[next]:
		next = (next + 1) % WINGS.size()
	if next == int(Journey.settings.wing):
		_wing.text = "%d flags for a new wing" % (4 if Journey.flags.size() < 4 else 8)
		return
	Journey.settings.wing = next
	Sfx.play("tap")
	settings_changed.emit()
	_wing.text = "Wing: %s" % WINGS[next]


func _toggle(setting: String) -> void:
	Journey.settings[setting] = not Journey.settings[setting]
	settings_changed.emit()
	Sfx.play("tap")
	var focused := get_viewport().gui_get_focus_owner()
	refresh()
	if focused:
		focused.grab_focus()


func _on_again() -> void:
	if not _sure:
		_sure = true
		_again.text = "Really start over?"
		return
	_sure = false
	Journey.start_over()
	Journey.save()
	on_title = false
	close()
	restarted.emit()
