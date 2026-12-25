class_name Menu
extends CanvasLayer
## The title screen and the pause menu. Both are the same few things over the live mountain: the
## name, one big button, and quiet round entries below it. Whatever needs more room opens as a
## sheet.

signal started
signal restarted
signal map_wanted
signal rescue_wanted
signal settings_changed

const FADE := 0.35
const EDGE := 26.0  # from the bottom of the screen
const NARROW := 900.0  # a window less wide than this is an upright one

var on_title := true

var _shade := ColorRect.new()
var _name := Label.new()
var _front := VBoxContainer.new()
var _pennants: Pennants
var _go := Button.new()
var _entries := HFlowContainer.new()
var _sheet := Sheet.new()
var _tween: Tween
var _opened_from: Control  # gets the focus back when a sheet is closed

@onready var _root: Control = $Root


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_shade.color = Color(0.08, 0.14, 0.27, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.theme_type_variation = &"Heading"
	_name.text = "Powderwing"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_front.alignment = BoxContainer.ALIGNMENT_END
	_front.add_theme_constant_override("separation", 18)
	_go.theme_type_variation = &"Go"
	_go.icon = Icons.of("play")
	_go.expand_icon = true
	_go.add_theme_constant_override("icon_max_width", 34)
	_go.add_theme_constant_override("h_separation", 14)
	for kind: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		_go.add_theme_color_override("icon_%s_color" % kind, Color(0.09, 0.16, 0.29))
	_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_go.pressed.connect(_on_go)
	_entries.alignment = FlowContainer.ALIGNMENT_CENTER
	_entries.add_theme_constant_override("h_separation", 8)
	for part: Control in [_shade, _name, _front, _sheet]:
		_root.add_child(part)
	_pennants = Pennants.new()
	for part: Control in [_pennants, _go, _entries]:
		_front.add_child(part)
	_front.minimum_size_changed.connect(_arrange, CONNECT_DEFERRED)
	for plan: Array in [
		["map", "Map", _on_map],
		["gear", "Ride", func() -> void: _open_gear()],
		["pad", "Controls", func() -> void: _open("Controls", ControlsPage.new())],
		["sliders", "Settings", func() -> void: _open_settings()],
		["flag", "Last flag", _on_back],
		["full", "Full screen", _on_fill],
		["door", "Quit", _on_quit],
	]:
		_entries.add_child(Entry.make(plan[0], plan[1], plan[2]))
	_sheet.closed.connect(_on_sheet_closed)
	get_viewport().size_changed.connect(_arrange)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if event.is_action_pressed("pause") and not on_title and not get_tree().paused:
			open()
			get_viewport().set_input_as_handled()
		return
	var is_back := event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")
	if is_back:
		if _sheet.visible:
			_sheet.close()
		elif not on_title:
			close()
		get_viewport().set_input_as_handled()
	elif get_viewport().gui_get_focus_owner() == null and _is_step(event):
		# Somebody takes the keys or the pad after the mouse or a finger.
		(_go if not _sheet.visible else _sheet.first_button()).grab_focus()
		get_viewport().set_input_as_handled()


func _is_step(event: InputEvent) -> bool:
	for action: String in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_focus_next"]:
		if event.is_action_pressed(action):
			return true
	return false


func show_title() -> void:
	on_title = true
	_appear()


func open() -> void:
	get_tree().paused = true
	Sfx.play("tap")
	_appear()


func close() -> void:
	_sheet.visible = false
	_opened_from = null
	visible = false
	get_tree().paused = false
	Journey.save()


func _appear() -> void:
	visible = true
	_refresh()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_shade.color.a = 0.0
	_tween.tween_property(_shade, "color:a", 0.0 if on_title else 0.45, FADE)
	_front.modulate.a = 0.0
	_tween.tween_property(_front, "modulate:a", 1.0, FADE).set_trans(Tween.TRANS_SINE)
	if Keys.device != Keys.Device.TOUCH:
		_go.grab_focus(Keys.device == Keys.Device.KEYBOARD)


func _refresh() -> void:
	var is_new := on_title and Journey.flags.is_empty()
	_go.text = "Play" if is_new else "Continue"
	_name.visible = on_title
	_pennants.visible = not is_new
	_pennants.refresh()
	for entry: Entry in _entries.get_children():
		match entry.sign_name:
			"map", "flag":
				entry.visible = not on_title
			"full":
				entry.visible = Page.can_fill() and not Page.is_full()
			"door":
				entry.visible = OS.has_feature("pc")
	_arrange()


## Name on top, the rest at the bottom, inside of what is safe to use.
func _arrange() -> void:
	var safe := Page.safe_area(get_viewport())
	var plan := Page.name_place(get_viewport().get_visible_rect().size)
	_name.add_theme_font_size_override("font_size", plan.x)
	_name.reset_size()
	_name.position = Vector2(safe.get_center().x - _name.size.x / 2.0, safe.position.y + plan.y)
	var wide := minf(safe.size.x - 24.0, 900.0)
	_entries.custom_minimum_size.x = wide
	_front.reset_size()
	_front.size.x = wide
	_front.position.x = safe.get_center().x - _front.size.x / 2.0
	# On the title it leaves the view free, in the pause it comes to the middle.
	var free := safe.size.y - _front.size.y - EDGE
	_front.position.y = safe.position.y + (free if on_title else free * 0.62)
	_sheet.arrange()


func _open(title: String, page: Control) -> void:
	Sfx.play("tap")
	if not _sheet.visible:
		_opened_from = get_viewport().gui_get_focus_owner()
	_front.visible = false
	_name.visible = false
	_sheet.open(title, page)


func _open_gear() -> void:
	var page := GearPage.new()
	page.changed.connect(settings_changed.emit)
	_open("What do you ride?", page)


func _open_settings() -> void:
	var page := SettingsPage.new()
	page.changed.connect(settings_changed.emit)
	page.start_over_wanted.connect(_on_again)
	_open("Settings", page)


func _on_sheet_closed() -> void:
	_front.visible = true
	_name.visible = on_title
	Journey.save()
	_refresh()
	if Keys.device == Keys.Device.TOUCH:
		return
	if _opened_from and _opened_from.is_visible_in_tree():
		_opened_from.grab_focus()
	else:
		_go.grab_focus()


func _on_go() -> void:
	Sfx.play("tap")
	go()


func go() -> void:
	if on_title:
		on_title = false
		_leave_title()
		started.emit()
	else:
		close()


## The name goes up and the buttons fade while the view comes down to the player.
func _leave_title() -> void:
	_sheet.visible = false
	get_viewport().gui_release_focus()
	visible = false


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
	await get_tree().create_timer(0.4, true, false, true).timeout
	_refresh()


func _on_quit() -> void:
	Journey.save()
	get_tree().quit()


## Asks first, because all flags come down.
func _on_again() -> void:
	if _sheet.visible and _sheet.page() is SurePage:
		_start_over()
		return
	var page := SurePage.new()
	page.sure.connect(_start_over)
	page.not_sure.connect(_sheet.close)
	_open("Start over?", page)


func _start_over() -> void:
	Sfx.play("tap")
	Journey.start_over()
	Journey.save()
	on_title = false
	close()
	restarted.emit()


class SurePage:
	extends VBoxContainer
	signal sure
	signal not_sure

	var _keep := Button.new()

	func _ready() -> void:
		add_theme_constant_override("separation", 22)
		var words := Label.new()
		words.text = "All your flags come down."
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(words)
		var row := HFlowContainer.new()
		row.custom_minimum_size.x = 416.0
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 16)
		add_child(row)
		var again := Button.new()
		for pair: Array in [[_keep, "Keep my flags"], [again, "Start over"]]:
			var button: Button = pair[0]
			button.text = pair[1]
			button.custom_minimum_size = Vector2(200.0, 72.0)
			row.add_child(button)
		_keep.pressed.connect(func() -> void: not_sure.emit())
		again.pressed.connect(func() -> void: sure.emit())

	func focus_here() -> void:
		_keep.grab_focus()
