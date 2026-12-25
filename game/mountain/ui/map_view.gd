class_name MapView
extends Control
## A painted map of the whole mountain. Tap a flag to make it the next goal, or to go back to it if
## it flies already.

signal closed
signal travel_wanted(id: String)

const PAPER := Color("eef4fb")
const INK := Color("24385c")
const LIFT := Color("d9573f")
const ICE := Color("2f86b8")

@export var rider: Rider

var _picture: Texture2D = preload("res://mountain/world/map.webp")
var _frame := Rect2()
var _picked := ""  # a flag that can be travelled to
var _travel := Button.new()


func _ready() -> void:
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	var button := Button.new()
	button.text = "Close"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(close)
	add_child(button)
	button.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 24)
	button.grow_horizontal = GROW_DIRECTION_BEGIN
	_travel.focus_mode = Control.FOCUS_NONE
	_travel.visible = false
	_travel.pressed.connect(_on_travel)
	add_child(_travel)
	_travel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 40)
	_travel.grow_horizontal = GROW_DIRECTION_BOTH
	_travel.grow_vertical = GROW_DIRECTION_BEGIN


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("map") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	queue_redraw()


func close() -> void:
	visible = false
	_pick("")
	closed.emit()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if (
		event is not InputEventMouseButton
		or not event.pressed
		or event.button_index != MOUSE_BUTTON_LEFT
	):
		return
	var best := ""
	var best_away := 56.0 if Keys.device == Keys.Device.TOUCH else 36.0
	for flag: Dictionary in Land.places.flags:
		var away: float = (_at(Land.vec(flag.p)) + Vector2(4, -14)).distance_to(event.position)
		if away < best_away:
			best = flag.id
			best_away = away
	if best != "":
		Journey.goal = "" if Journey.goal == best else best
		_pick(Journey.goal)
		Sfx.play("tap")
	elif not _frame.has_point(event.position):
		close()
	accept_event()


## Offers the way back to a flag that flies already.
func _pick(id: String) -> void:
	_picked = id if id in Journey.flags else ""
	_travel.visible = _picked != ""
	for flag: Dictionary in Land.places.flags:
		if flag.id == _picked:
			_travel.text = "Go to %s" % flag.name


func _on_travel() -> void:
	var there := _picked
	Journey.goal = ""
	close()
	travel_wanted.emit(there)


func _at(world: Vector3) -> Vector2:
	return (
		_frame.position
		+ (Vector2(world.x, world.z) / (2.0 * Land.HALF) + Vector2.ONE * 0.5) * _frame.size
	)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.17, 0.30, 0.55))
	var side := minf(size.x, size.y) - 56.0
	_frame = Rect2((size - Vector2.ONE * side) / 2.0, Vector2.ONE * side)
	draw_style_box(_card(), _frame.grow(10.0))
	draw_texture_rect(_picture, _frame, false)
	var font := get_theme_default_font()
	for lift: Dictionary in Land.places.lifts:
		var a := _at(Land.vec(lift.supports[0].p))
		var b := _at(Land.vec(lift.supports[-1].p))
		draw_line(a, b, Color.WHITE, 5.0, true)
		draw_line(a, b, LIFT, 2.5, true)
		for stop: String in lift.stops:
			var pad: Array = Land.places.pads[stop]
			draw_circle(_at(Vector3(pad[0], 0, pad[2])), 6.0, Color.WHITE, true, -1.0, true)
			draw_circle(_at(Vector3(pad[0], 0, pad[2])), 4.0, LIFT, true, -1.0, true)
	var rink: Array = Land.places.ice.rink
	_draw_skate(_at(Vector3(rink[0], 0.0, rink[1])) - Vector2(30.0, 0.0))
	for flag: Dictionary in Land.places.flags:
		var at := _at(Land.vec(flag.p))
		var is_up: bool = flag.id in Journey.flags
		var is_goal: bool = flag.id == Journey.goal
		if is_goal:
			draw_circle(at + Vector2(4, -13), 21.0, Color(1, 1, 1, 0.85), true, -1.0, true)
		var cloth := PackedVector2Array(
			[at + Vector2(0, -26), at + Vector2(17, -20), at + Vector2(0, -13)]
		)
		draw_line(at, at + Vector2(0, -26), INK, 3.0, true)
		draw_colored_polygon(cloth, LIFT if is_up else Color("fdfeff"))
		draw_polyline(cloth, INK, 1.5, true)
		var text: String = flag.name
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var spot := at + Vector2(-wide / 2.0, 16)
		draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, PAPER)
		draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	var here := _at(rider.position)
	var way := Vector2(rider.forward().x, rider.forward().z)
	var wing := way.orthogonal()
	var arrow := PackedVector2Array(
		[
			here + way * 15.0,
			here - way * 9.0 + wing * 9.0,
			here - way * 4.0,
			here - way * 9.0 - wing * 9.0
		]
	)
	draw_circle(here, 19.0, Color(1, 1, 1, 0.9), true, -1.0, true)
	draw_colored_polygon(arrow, Color("2f7fd1"))


## The sign for a place to skate.
func _draw_skate(at: Vector2) -> void:
	draw_circle(at, 13.0, Color.WHITE, true, -1.0, true)
	draw_circle(at, 11.0, ICE, true, -1.0, true)
	var boot := PackedVector2Array(
		[
			at + Vector2(-5.0, -7.0),
			at + Vector2(-0.5, -7.0),
			at + Vector2(0.5, -2.0),
			at + Vector2(5.0, 0.0),
			at + Vector2(6.0, 3.0),
			at + Vector2(-5.0, 3.0)
		]
	)
	draw_colored_polygon(boot, Color.WHITE)
	for x: float in [-3.0, 3.5]:
		draw_line(at + Vector2(x, 3.0), at + Vector2(x, 6.0), Color.WHITE, 1.5, true)
	draw_line(at + Vector2(-6.0, 6.0), at + Vector2(7.0, 6.0), Color.WHITE, 1.5, true)


func _card() -> StyleBoxFlat:
	var card := StyleBoxFlat.new()
	card.bg_color = PAPER
	card.set_corner_radius_all(16)
	return card
