class_name Hud
extends CanvasLayer
## The few things written on screen: a place name when you arrive, a small tag beside the rider
## while a combo runs, one hint or lift button at the bottom. All of it fades when not needed.

signal ride_wanted(up: bool)

const SOFT_LANDING := 3.0  # metres a second towards the ground

@export var rider: Rider
@export var flags: Flags

var offers := Offers.new()

var _place := VBoxContainer.new()
var _place_name := Label.new()
var _place_note := Label.new()
var _tag := ComboTag.new()
var _gain := Label.new()
var _hint := HintLine.new()
var _hint_id := ""
var _hint_device := Keys.Device.KEYBOARD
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
	# What the hands feel, on pads that can shake. Only what is worth it.
	rider.landed.connect(_feel_landing)
	rider.bumped.connect(Keys.rumble.bind(0.35, 0.12))
	rider.wing_opened.connect(Keys.rumble.bind(0.2, 0.15))
	rider.fell.connect(func(_push: Vector3) -> void: Keys.rumble(0.7, 0.3))


func _process(delta: float) -> void:
	_follow_rider(delta)
	_choose_hint(delta)


## Something the player can do here, see offers.gd. Call it in every physics step while it is
## possible.
func offer(id: String, text: String, run: Callable, rank := 0) -> void:
	offers.offer(id, text, run, rank)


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
	var lesson := _lesson()
	var want: String = lesson[0] if lesson else ""
	if want != _hint_id or Keys.device != _hint_device:
		_hint_id = want
		_hint_device = Keys.device
		_hint_time = 0.0
		if want != "":
			_hint.say(lesson.slice(1))
	_hint_time += delta
	var is_shown := want != "" and _hint_time > 0.4 and not offers.visible
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if is_shown else 0.0, delta * 4.0)


func _knows(what: String) -> bool:
	return what in Journey.learned


## Notes that something is understood, once it was done or seen long enough.
func _learn(what: String, is_done: bool) -> void:
	if is_done and _hint_id == what:
		Journey.learn(what)


## What to teach now: its name, then pairs of an action (or a picture for fingers) and a few words.
func _lesson() -> Array:
	var lesson := []
	match rider.state:
		Rider.State.WALK:
			lesson = _lesson_on_foot()
		Rider.State.SKI:
			lesson = _lesson_on_skis()
		Rider.State.SKATE:
			_learn("whirl", absf(rider.skating.whirled) > TAU * 2.0 or _hint_time > 14.0)
			lesson = ["whirl", ["trick", "Hold to spin on one foot"]]
		Rider.State.AIR:
			lesson = ["wing", ["jump", "Open your wing"]] if rider.can_open_wing() else []
		Rider.State.GLIDE:
			_learn("fold", _hint_time > 6.0)
			lesson = ["fold", ["jump", "Fold the wing"], ["tuck", "Dive"]]
		Rider.State.RIDE:
			_learn("ride", _hint_time > 8.0)
			lesson = ["ride", ["jump", "Hop off"], ["tuck", "Faster"]]
	return [] if lesson and _knows(lesson[0]) else lesson


func _lesson_on_foot() -> Array:
	_learn("walk", rider.speed() > 2.0 and _hint_time > 3.0)
	_learn("look", _hint_time > 7.0)
	if not _knows("walk"):
		return ["walk", ["move", "Move"]]
	if Keys.device == Keys.Device.TOUCH and not _knows("look"):
		return ["look", ["look", "Look around"]]
	return ["ski", ["", "Go downhill and your skis start to run"]]


func _lesson_on_skis() -> Array:
	Journey.learn("ski")
	_learn("tuck", rider.tucked and _hint_time > 1.5)
	_learn("trick", rider.drifting and _hint_time > 1.5)
	_learn("jump", _hint_time > 6.0)
	if not _knows("tuck"):
		return ["tuck", ["tuck", "Hold to go faster"]]
	if not _knows("trick"):
		return ["trick", ["trick", "Hold to drift"]]
	if Keys.device == Keys.Device.TOUCH and not _knows("jump"):
		return ["jump", ["flick", "Flick up to jump, and again to fly"]]
	return []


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
	for bar: Control in [_hint, offers]:
		_root.add_child(bar)
		bar.set_anchors_and_offsets_preset(
			Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40
		)
		bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		bar.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _feel_landing(hard: float) -> void:
	if hard > SOFT_LANDING:
		Keys.rumble(clampf(hard / 16.0, 0.15, 0.7), 0.16)
