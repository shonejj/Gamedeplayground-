extends Node
## Draws the 3D world at low resolution and scales it up by a whole number, so every game pixel is
## a perfect square on any screen size.

const LEVEL_MARGIN := 2  # spare game pixels around the edge for smooth scrolling

@onready var _world: SubViewport = $World
@onready var _screen: TextureRect = $Picture/Screen
@onready var _rig: CameraRig = $World/Level/CameraRig


func _enter_tree() -> void:
	Game.load_game()


func _ready() -> void:
	# After the camera (10) and sprites (20).
	process_priority = 30
	_screen.texture = _world.get_texture()
	print("GAME_READY")


func _process(_delta: float) -> void:
	var window := Vector2(get_window().size)
	var scale_up := pixel_scale(window.y, _rig.view_lines)
	var view := Vector2i((window / scale_up).ceil()) + Vector2i.ONE * LEVEL_MARGIN
	# Even sizes keep the camera centre on a pixel corner.
	view += Vector2i(view.x % 2, view.y % 2)
	if _world.size != view:
		_world.size = view
	var ui_scale := get_viewport().get_final_transform().get_scale().x
	var offset := (window - Vector2(view * scale_up)) / 2.0
	offset += Vector2(-_rig.subpixel.x, _rig.subpixel.y) * scale_up
	_screen.size = Vector2(view * scale_up) / ui_scale
	_screen.position = offset.round() / ui_scale


## How many screen pixels each game pixel covers.
static func pixel_scale(window_height: float, view_lines: int) -> int:
	return maxi(1, roundi(window_height / view_lines))
