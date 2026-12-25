class_name Opening
extends Control
## The opening picture of the apps: night turns to morning on the mountain while everything loads,
## and a tiny skier comes down. In a browser the page shows the same (web/page.html). The pictures
## are made by tools/world/make_opening.py.

const FOLDER := "res://mountain/web/opening_%s.webp"
const PICTURE := Vector2(1600.0, 900.0)
const FLAKES := 90
const JACKET := Color("f2765a")
const TROUSERS := Color("22335a")

## How far everything is, 0 to 1.
var part := 0.0

var _name: Label
var _line := PackedVector2Array()
var _night: Texture2D
var _dawn: Texture2D
var _start: Texture2D
var _puff := GradientTexture2D.new()
var _time := 0.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR
	_start = load("res://mountain/ui/opening_start.png")
	_night = load(FOLDER % "night")
	_dawn = load(FOLDER % "dawn")
	var plan: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://mountain/ui/opening.json")
	)
	for i in range(0, (plan.line as Array).size(), 2):
		_line.append(Vector2(plan.line[i], plan.line[i + 1]))
	_puff.fill = GradientTexture2D.FILL_RADIAL
	_puff.fill_from = Vector2(0.5, 0.5)
	_puff.fill_to = Vector2(1.0, 0.5)
	_puff.gradient = Gradient.new()
	_puff.gradient.colors = [Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)]
	_name = _heading()
	add_child(_name)
	resized.connect(_place_name)
	_place_name()


## The name as on the title screen, so it stays where it is when this fades away.
func _heading() -> Label:
	var made := Label.new()
	made.theme_type_variation = &"Heading"
	made.text = "Powderwing"
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	return made


func _place_name() -> void:
	var plan := Page.name_place(get_viewport_rect().size)
	_name.add_theme_font_size_override("font_size", plan.x)
	_name.offset_top = plan.y


func _process(delta: float) -> void:
	_time += minf(delta, 0.1)
	queue_redraw()


func _draw() -> void:
	# The picture fills the screen, whatever its shape. More is cut off below than above the peak.
	var k := maxf(size.x / PICTURE.x, size.y / PICTURE.y)
	var from := (size - PICTURE * k) * Vector2(0.5, 0.2)
	var all := Rect2(from, PICTURE * k)
	draw_texture_rect(_start, all, false)
	draw_texture_rect(_night, all, false, Color(1.0, 1.0, 1.0, smoothstep(0.0, 0.5, _time)))
	draw_texture_rect(_dawn, all, false, Color(1.0, 1.0, 1.0, part))
	draw_set_transform(from, 0.0, Vector2.ONE * k)
	_draw_mist(0.55, 0.32, 0.14)
	_draw_way()
	_draw_mist(0.80, 0.55, 0.23)
	draw_set_transform(Vector2.ZERO)
	_draw_snow()


func _draw_mist(high: float, strength: float, pace: float) -> void:
	for i in 3:
		var x := (0.18 + 0.33 * i) * PICTURE.x + sin(_time * pace + i * 2.1) * 90.0
		var wide := Vector2(1150.0, 130.0 + 40.0 * i)
		var place := Rect2(Vector2(x, high * PICTURE.y + 14.0 * (i % 2)) - wide / 2.0, wide)
		draw_texture_rect(_puff, place, false, Color(0.89, 0.93, 1.0, strength))


func _draw_way() -> void:
	var last := _line.size() - 1
	var reached := clampf(part, 0.0, 1.0) * last
	var i := mini(int(reached), last - 1)
	var at := _line[i].lerp(_line[i + 1], reached - i)
	var track := _line.slice(0, i + 1)
	track.append(at)
	if track.size() > 1:
		draw_polyline(track, Color(1.0, 1.0, 1.0, 0.8), 2.2, true)
	var lean := 1.0 if _line[i + 1].x > _line[i].x else -1.0
	draw_line(at + Vector2(-6.0 * lean, 0.0), at + Vector2(6.0 * lean, 2.0), TROUSERS, 1.6, true)
	draw_line(at + Vector2(0.0, 1.0), at + Vector2(-0.6 * lean, -5.0), TROUSERS, 4.0, true)
	draw_circle(at + Vector2(0.4 * lean, -8.6), 2.6, JACKET, true, -1.0, true)


func _draw_snow() -> void:
	var room := size + Vector2.ONE * 20.0
	for i in FLAKES:
		var near := 0.35 + 0.65 * fposmod(i * 0.618, 1.0)
		var x := i * 137.5 - _time * 12.0 * near + sin(_time * 0.6 + i) * 9.0
		var y := i * 71.3 + _time * 38.0 * near
		var at := Vector2(fposmod(x, room.x), fposmod(y, room.y)) - Vector2.ONE * 10.0
		draw_circle(at, 2.2 * near, Color(1.0, 1.0, 1.0, 0.7 * near))
