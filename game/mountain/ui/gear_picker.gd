class_name GearPicker
extends VBoxContainer
## Choose what to ride down on: a picture and a word for each. One tap takes it, another tap on the
## same picture shows it in the next colour. Works with keys, pads, mouse and fingers, and fits
## wide and upright screens by itself.
##
## Put it anywhere: it reads and saves the choice alone and says "picked" when it has changed.

signal picked

const CARD := Vector2(214.0, 232.0)
const GAP := 14
const DARK := Color(0.09, 0.16, 0.29)

static var _pictures := {}

var _grid := GridContainer.new()
var _cards: Array[Button] = []
var _foot := Button.new()


static func picture_of(gear: Gear, look: int) -> Texture2D:
	var id := gear.looks[look % gear.looks.size()] if gear.looks else gear.id
	if id not in _pictures:
		_pictures[id] = load("res://mountain/ui/gear_%s.png" % id)
	return _pictures[id]


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", GAP)
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_grid)
	for gear in Gear.all():
		_cards.append(_make_card(gear))
	_foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_foot.custom_minimum_size = Vector2(300.0, 64.0)
	_foot.pressed.connect(_on_foot)
	add_child(_foot)
	get_viewport().size_changed.connect(_arrange)
	visibility_changed.connect(refresh)
	_arrange()
	refresh()


## For keyboards and pads: start on what is chosen now.
func focus_here() -> void:
	for i in _cards.size():
		if Gear.all()[i].id == Journey.settings.gear:
			_cards[i].grab_focus()


func refresh() -> void:
	if not is_node_ready():
		return
	var mine := Gear.of(Journey.settings.gear)
	for i in _cards.size():
		var gear := Gear.all()[i]
		var is_mine := gear == mine
		var card := _cards[i]
		card.set_pressed_no_signal(is_mine)
		(card.get_node("Picture") as TextureRect).texture = picture_of(
			gear, int(Journey.settings.gear_look) if is_mine else 0
		)
		_color(card)
	_foot.text = "Right foot in front" if Journey.settings.goofy else "Left foot in front"
	# It keeps its place, or everything would jump up and down.
	_foot.modulate.a = 1.0 if mine.is_sideways() else 0.0
	_foot.disabled = not mine.is_sideways()
	_foot.focus_mode = Control.FOCUS_ALL if mine.is_sideways() else Control.FOCUS_NONE


func _make_card(gear: Gear) -> Button:
	var card := Button.new()
	card.toggle_mode = true
	card.custom_minimum_size = CARD
	card.tooltip_text = gear.title
	for look: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var is_light := look != "normal"
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.93, 0.96, 1.0, 0.95) if is_light else Color(DARK, 0.66)
		if look == "hover":
			box.bg_color = Color(0.30, 0.42, 0.62, 0.85)
		box.set_corner_radius_all(28)
		card.add_theme_stylebox_override(look, box)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(1.0, 0.80, 0.42)
	ring.set_border_width_all(5)
	ring.set_corner_radius_all(30)
	ring.set_expand_margin_all(3.0)
	card.add_theme_stylebox_override("focus", ring)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_bottom = -44.0
	picture.offset_top = 6.0
	card.add_child(picture)
	var word := Label.new()
	word.name = "Word"
	word.text = gear.title
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	word.offset_top = -44.0
	card.add_child(word)
	card.pressed.connect(_on_card.bind(gear))
	_grid.add_child(card)
	return card


func _color(card: Button) -> void:
	var tint := DARK if card.button_pressed else Color.WHITE
	card.get_node("Word").add_theme_color_override("font_color", tint)


## Side by side where there is room, else two by two.
func _arrange() -> void:
	var screen := get_viewport_rect().size
	var in_a_row := screen.x >= (CARD.x + GAP) * _cards.size() + 40.0
	_grid.columns = _cards.size() if in_a_row else 2


func _on_card(gear: Gear) -> void:
	Sfx.play("tap")
	var settings := Journey.settings
	if settings.gear == gear.id:
		settings.gear_look = (int(settings.gear_look) + 1) % maxi(gear.looks.size(), 1)
	else:
		settings.gear = gear.id
		settings.gear_look = 0
	_tell()


func _on_foot() -> void:
	Sfx.play("tap")
	Journey.settings.goofy = not Journey.settings.goofy
	_tell()


func _tell() -> void:
	refresh()
	Journey.save()
	picked.emit()
