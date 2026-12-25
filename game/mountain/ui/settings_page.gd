class_name SettingsPage
extends GridContainer
## Sounds, picture and starting over. Everything is changed with one tap and heard or seen at once.

signal changed
signal start_over_wanted

const LOOKS: Array[String] = ["Best", "Fine", "Light", "Simple"]

var _rows := {}  # setting: its button


class Row:
	extends Button
	var _value := Label.new()

	func _init(sign_id: String, text: String, run: Callable) -> void:
		theme_type_variation = &"Row"
		custom_minimum_size = Vector2(396.0, 66.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pressed.connect(run)
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 16)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 20.0
		line.offset_right = -20.0
		add_child(line)
		var picture := TextureRect.new()
		picture.texture = Icons.of(sign_id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(32.0, 32.0)
		var words := Label.new()
		words.text = text
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for part: Control in [picture, words, _value]:
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
			part.size_flags_vertical = Control.SIZE_EXPAND_FILL
			line.add_child(part)
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	func show_value(text: String, is_on: bool) -> void:
		_value.text = text
		_value.modulate.a = 1.0 if is_on else 0.55


func _ready() -> void:
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 10)
	_add("sound", "sound", "Sounds", _switch.bind("sound"))
	_add("music", "music", "Music", _switch.bind("music"))
	_add("quality", "picture", "Picture", _next_quality)
	_add("blur", "blur", "Soft edges", _switch.bind("blur"))
	if not Input.get_connected_joypads().is_empty():
		_add("rumble", "rumble", "Rumble", _switch.bind("rumble"))
	if Page.can_fill():
		_add("full", "full", "Full screen", _fill)
	if not Journey.flags.is_empty():
		_add("again", "again", "Start over", func() -> void: start_over_wanted.emit())
	get_viewport().size_changed.connect(_arrange)
	_arrange()
	refresh()


func focus_here() -> void:
	(_rows.sound as Button).grab_focus()


func refresh() -> void:
	for id: String in _rows:
		var row: Row = _rows[id]
		match id:
			"again":
				row.show_value("", true)
			"full":
				row.show_value("on" if Page.is_full() else "off", Page.is_full())
			"quality":
				var wish := int(Journey.settings.get("quality", -1))
				row.show_value(LOOKS[wish] if wish >= 0 else "Automatic", true)
			_:
				var is_on := bool(Journey.settings.get(id, true))
				row.show_value("on" if is_on else "off", is_on)


func _add(id: String, sign_id: String, text: String, run: Callable) -> void:
	var row := Row.new(sign_id, text, run)
	row.name = id
	_rows[id] = row
	add_child(row)


func _arrange() -> void:
	columns = 2 if get_viewport_rect().size.x > 940.0 else 1


func _switch(id: String) -> void:
	Journey.settings[id] = not bool(Journey.settings.get(id, true))
	_tell()
	if id == "rumble" and Journey.settings.rumble:
		Keys.rumble(0.5, 0.25)


## Automatic, then from the best picture to the simplest one.
func _next_quality() -> void:
	var next := int(Journey.settings.get("quality", -1)) + 1
	Journey.settings.quality = next if next < LOOKS.size() else -1
	_tell()


func _fill() -> void:
	Page.fill()
	_tell()
	await get_tree().create_timer(0.4, true, false, true).timeout
	refresh()


func _tell() -> void:
	Sfx.play("tap")
	changed.emit()
	refresh()
