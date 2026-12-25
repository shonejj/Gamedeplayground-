class_name Hud
extends CanvasLayer
## The few things written on screen: a place name when you arrive, a small tag beside the rider
## while a combo runs, one hint or lift button at the bottom. All of it fades when not needed.

signal ride_wanted(up: bool)
signal rescue_wanted
signal gear_wanted

@export var rider: Rider
@export var flags: Flags

var _place := VBoxContainer.new()
var _place_name := Label.new()
var _place_note := Label.new()
var _tag := ComboTag.new()
var _gain := Label.new()
var _hint := PanelContainer.new()
var _hint_text := Label.new()
var _buttons := HBoxContainer.new()
var _up := Button.new()
var _down := Button.new()
var _back := Button.new()
var _change := Button.new()
var _hint_id := ""
var _hint_time := 0.0
var _place_tween: Tween

@onready var _root: Control = $Root


func _ready() -> void:
	_build()
	rider.combo.changed.connect(_on_combo_changed)
	rider.combo.banked.connect(_on_banked)
	flags.raised.connect(_on_flag_raised)
	flags.arrived.connect(func(place: String) -> void: show_place(place, ""))
	rider.wing_opened.connect(Journey.learn.bind("wing"))


func _process(delta: float) -> void:
	_follow_rider(delta)
	_choose_hint(delta)


## Lift buttons for the station the rider stands on. Called every frame.
## rescue: the rider has been trying to leave a place for a while.
func offer(can_go_up: bool, can_go_down: bool, rescue: bool, rack := false) -> void:
	_up.visible = can_go_up
	_down.visible = can_go_down
	_back.visible = rescue and not can_go_up and not can_go_down
	_change.visible = rack
	_change.text = Keys.label("interact", "Take another")
	_buttons.visible = can_go_up or can_go_down or rescue or rack
	_back.text = Keys.label("interact", "Back to the last flag")
	_up.text = Keys.label("interact", "Ride up")
	_down.text = Keys.label("trick" if can_go_up else "interact", "Ride down")
	# Fingers are read in touch.gd, where every one of them counts.
	var by_touch := Keys.device == Keys.Device.TOUCH
	for button: Button in [_up, _down, _back, _change]:
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if by_touch else Control.MOUSE_FILTER_STOP
		button.custom_minimum_size = Vector2(210, 74) if by_touch else Vector2.ZERO


## The button under a finger, if any.
func button_at(where: Vector2) -> Button:
	for button: Button in [_up, _down, _back, _change]:
		if button.is_visible_in_tree() and button.get_global_rect().grow(12.0).has_point(where):
			return button
	return null


func press(button: Button) -> void:
	if button == _back:
		rescue_wanted.emit()
	elif button == _change:
		gear_wanted.emit()
	else:
		ride_wanted.emit(button == _up)


func show_place(title: String, note: String) -> void:
	_place_name.text = title
	_place_note.text = note
	_place_note.visible = note != ""
	if _place_tween:
		_place_tween.kill()
	_place_tween = create_tween()
	_place_tween.tween_property(_place, "modulate:a", 1.0, 0.5)
	_place_tween.tween_interval(2.6)
	_place_tween.tween_property(_place, "modulate:a", 0.0, 1.0)


func _on_flag_raised(_id: String, place: String) -> void:
	var total: int = Land.places.flags.size()
	var count := Journey.flags.size()
	show_place(
		place, "%d of %d flags" % [count, total] if count < total else "Every flag is flying"
	)


func _on_combo_changed() -> void:
	var combo := rider.combo
	if combo.chain == 0:
		return
	_tag.say(combo.latest, combo.chain)


func _on_banked(points: int, chain: int) -> void:
	if chain < 2:
		return
	_gain.text = "+%d" % points
	_gain.position = _tag.position + Vector2(18, 0)
	_gain.modulate.a = 1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_gain, "position:y", _gain.position.y - 46.0, 1.3).set_ease(Tween.EASE_OUT)
	tween.tween_property(_gain, "modulate:a", 0.0, 1.3).set_ease(Tween.EASE_IN)


func _follow_rider(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var spot := camera.unproject_position(rider.visible_position + Vector3.UP * 1.3)
	var aside := Vector2(64, 34) if rider.state == Rider.State.GLIDE else Vector2(58, -44)
	_tag.follow(spot + Vector2(14.0, 0.0), aside, delta)
	var seen := smoothstep(0.0, 0.18, rider.combo.freshness()) if rider.combo.chain > 0 else 0.0
	_tag.modulate.a = move_toward(_tag.modulate.a, seen, delta * 7.0)


## Teaches one thing at a time, and never again once the player has done it.
func _choose_hint(delta: float) -> void:
	var want := ""
	var text := ""
	var touch := Keys.device == Keys.Device.TOUCH
	match rider.state:
		Rider.State.WALK:
			if "walk" not in Journey.learned:
				want = "walk"
				text = (
					"Drag on the left to move" if touch else "Move with W A S D or the arrow keys"
				)
				if Keys.device == Keys.Device.PAD:
					text = "Move with the left stick"
				if rider.speed() > 2.0 and _hint_time > 3.0:
					Journey.learn("walk")
			elif touch and "look" not in Journey.learned:
				want = "look"
				text = "Drag on the right to look around, two fingers zoom"
				if _hint_time > 7.0:
					Journey.learn("look")
			elif "ski" not in Journey.learned:
				want = "downhill"
				text = "Walk downhill and off you go"
		Rider.State.SKI:
			Journey.learn("ski")
			if "tuck" not in Journey.learned and "walk" in Journey.learned:
				want = "tuck"
				text = Keys.label("tuck", "Hold to go faster")
				if rider.tucked and _hint_time > 1.5:
					Journey.learn("tuck")
			elif "trick" not in Journey.learned:
				want = "trick"
				text = Keys.label("trick", "Hold to drift, or for tricks in the air")
				if rider.drifting and _hint_time > 1.5:
					Journey.learn("trick")
			elif touch and "jump" not in Journey.learned:
				want = "jump"
				text = "Flick up to jump, and again in the air to fly"
				if _hint_time > 6.0:
					Journey.learn("jump")
		Rider.State.SKATE:
			if "whirl" not in Journey.learned:
				want = "whirl"
				text = Keys.label("trick", "Hold to spin on one foot")
				if absf(rider.skating.whirled) > TAU * 2.0 or _hint_time > 14.0:
					Journey.learn("whirl")
		Rider.State.AIR:
			if "wing" not in Journey.learned and rider.can_open_wing():
				want = "wing"
				text = Keys.label("jump", "Open your wing")
		Rider.State.GLIDE:
			if "fold" not in Journey.learned:
				want = "fold"
				text = (
					"%s     %s" % [Keys.label("jump", "Fold the wing"), Keys.label("tuck", "Dive")]
				)
				if _hint_id == "fold" and _hint_time > 6.0:
					Journey.learn("fold")
		Rider.State.RIDE:
			if "ride" not in Journey.learned:
				want = "ride"
				text = "%s     %s" % [Keys.label("jump", "Hop off"), Keys.label("tuck", "Faster")]
				if _hint_id == "ride" and _hint_time > 8.0:
					Journey.learn("ride")
	if want != _hint_id:
		_hint_id = want
		_hint_time = 0.0
		if want != "":
			_hint_text.text = text
			_hint.reset_size()
	_hint_time += delta
	var is_shown := want != "" and _hint_time > 0.4 and not _buttons.visible
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if is_shown else 0.0, delta * 4.0)


func _build() -> void:
	_place.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 64
	)
	_place.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_place.modulate.a = 0.0
	_place.add_theme_constant_override("separation", -4)
	_root.add_child(_place)
	for pair: Array in [[_place_name, 46], [_place_note, 22]]:
		var label: Label = pair[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", pair[1])
		label.add_theme_color_override("font_shadow_color", Color(0.09, 0.16, 0.29, 0.55))
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_constant_override("shadow_outline_size", 10)
		_place.add_child(label)
	_root.add_child(_tag)
	_gain.modulate.a = 0.0
	_gain.add_theme_color_override("font_shadow_color", Color(0.09, 0.16, 0.29, 0.6))
	_gain.add_theme_constant_override("shadow_outline_size", 8)
	_root.add_child(_gain)
	_hint.modulate.a = 0.0
	_hint.add_child(_hint_text)
	_buttons.add_theme_constant_override("separation", 14)
	_buttons.visible = false
	for button: Button in [_up, _down, _back, _change]:
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(press.bind(button))
		_buttons.add_child(button)
	for bar: Control in [_hint, _buttons]:
		_root.add_child(bar)
		bar.set_anchors_and_offsets_preset(
			Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40
		)
		bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
