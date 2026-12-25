class_name Pennants
extends Control
## The flags of the mountain in a row: red ones fly already, pale ones wait. No words needed.

const STEP := 27.0
const UP := Color("f2765a")
const WAITS := Color(1.0, 1.0, 1.0, 0.42)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	refresh()


func refresh() -> void:
	var count: int = Land.places.flags.size()
	var in_row := mini(count, 16)
	custom_minimum_size = Vector2(in_row * STEP, ceilf(float(count) / in_row) * 34.0)
	queue_redraw()


func _draw() -> void:
	var i := 0
	var in_row := int(custom_minimum_size.x / STEP)
	for flag: Dictionary in Land.places.flags:
		var at := Vector2(i % in_row, i / in_row) * Vector2(STEP, 34.0)
		at.x += (size.x - custom_minimum_size.x) / 2.0 + 6.0
		var is_up: bool = flag.id in Journey.flags
		var cloth := PackedVector2Array(
			[at + Vector2(1.0, 3.0), at + Vector2(15.0, 8.0), at + Vector2(1.0, 14.0)]
		)
		draw_line(at + Vector2(0.0, 2.0), at + Vector2(0.0, 27.0), Color(1, 1, 1, 0.9), 2.0, true)
		draw_colored_polygon(cloth, UP if is_up else WAITS)
		i += 1
