class_name ComboTag
extends Control
## A small tag tied to the rider by a thin line. It names the trick and counts the combo.

const INK := Color(0.12, 0.16, 0.22, 0.86)
const PAPER := Color(0.97, 0.985, 1.0, 0.95)

var target := Vector2.ZERO  # the rider on the screen

var _count := Label.new()
var _name := Label.new()
var _pop := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	for pair: Array in [[_count, INK, 16], [_name, PAPER, 18]]:
		var label: Label = pair[0]
		label.add_theme_color_override("font_color", pair[1])
		label.add_theme_font_size_override("font_size", pair[2])
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_constant_override("shadow_outline_size", 0)
		add_child(label)


func say(trick: String, chain: int) -> void:
	_name.text = trick
	_count.visible = chain > 1
	_count.text = "COMBO  ×%d" % chain
	_count.reset_size()
	_name.reset_size()
	_count.position = Vector2(11.0, 1.0)
	var top := _count.size.y + 2.0 if chain > 1 else 0.0
	_name.position = Vector2(11.0, top + 2.0)
	size = Vector2(maxf(_name.size.x, 0.0) + 22.0, top + _name.size.y + 4.0)
	_pop = 1.0


func follow(spot: Vector2, side: Vector2, delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	target = spot
	var goal := spot + side
	if side.y < 0.0:
		goal.y -= size.y
	var room := get_parent_area_size() - size - Vector2(20, 20)
	goal = goal.clamp(Vector2(20, 20), room.max(Vector2(20, 20)))
	# The tag trails a little behind, as if hanging on the line.
	position = goal if modulate.a < 0.05 else position.lerp(goal, 1.0 - exp(-14.0 * delta))
	pivot_offset = Vector2(0.0, size.y)
	scale = Vector2.ONE * (1.0 + 0.14 * _pop * _pop)
	queue_redraw()


func _draw() -> void:
	var from := (target - position) / scale
	var edge := Vector2(0.0, clampf(from.y, 6.0, size.y - 6.0))
	var knee := Vector2(minf(from.x + absf(edge.y - from.y) * 0.4, -6.0), edge.y)
	draw_polyline([from, knee, edge], Color(1, 1, 1, 0.75), 1.5, true)
	draw_circle(from, 3.0, Color(1, 1, 1, 0.9), true, -1.0, true)
	var top := 0.0
	if _count.visible:
		top = _count.size.y + 2.0
		draw_rect(Rect2(0.0, 0.0, _count.size.x + 22.0, top), PAPER)
	draw_rect(Rect2(0.0, top, size.x, size.y - top), INK)
