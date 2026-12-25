class_name Icons
## The signs of menus and buttons. They all sit in one picture (tools/world/make_icons.py), so many
## of them are drawn in one step.

const NAMES: Array[String] = [
	"disc",
	"ring",
	"jump",
	"trick",
	"tuck",
	"map",
	"pause",
	"play",
	"gear",
	"pad",
	"sliders",
	"flag",
	"full",
	"door",
	"back",
	"again",
	"sound",
	"music",
	"picture",
	"blur",
	"rumble",
	"interact",
	"tick",
	"lock"
]
const CELL := 128.0
const COLUMNS := 5

static var _sheet: Texture2D
static var _made := {}


## One of the signs, white, for buttons and pictures.
static func of(id: String) -> AtlasTexture:
	if id not in _made:
		var part := AtlasTexture.new()
		part.atlas = _all()
		part.region = _place(id)
		_made[id] = part
	return _made[id]


## Draws one around a point, so many dots wide.
static func paint(on: CanvasItem, id: String, middle: Vector2, wide: float, color: Color) -> void:
	var box := Rect2(middle - Vector2.ONE * wide / 2.0, Vector2.ONE * wide)
	on.draw_texture_rect_region(_all(), box, _place(id), color)


static func _all() -> Texture2D:
	if _sheet == null:
		_sheet = load("res://mountain/ui/icons.png")
	return _sheet


static func _place(id: String) -> Rect2:
	var i := NAMES.find(id)
	return Rect2(Vector2(i % COLUMNS, i / COLUMNS) * CELL, Vector2.ONE * CELL)
