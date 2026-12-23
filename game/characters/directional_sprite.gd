class_name DirectionalSprite
extends Sprite3D
## Shows an 8-direction sheet made by tools/sprites/render_sprites.py.
##
## Picks the row that matches where the character faces compared to the camera, so characters look
## right from every camera angle. Also lines the picture up with the camera's pixel grid.

signal finished(anim: String)

const DIRECTIONS := 8

## Sheet name inside assets/sprites, without extension.
@export var sheet := "hero"
## Metres to pull the picture toward the camera so it does not cut into the floor or walls.
## Invisible on screen because the camera has no perspective.
@export var depth_bias := 0.7
@export var facing := Vector3.BACK

var anim := ""

var _anims := {}
var _columns := 1
var _time := 0.0
var _done := false


func _ready() -> void:
	# Run after the camera rig has moved.
	process_priority = 20
	top_level = true
	texture = load("res://assets/sprites/%s.png" % sheet)
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pixel_size = 1.0 / CameraRig.PIXELS_PER_UNIT
	var info: Dictionary = (load("res://assets/sprites/%s.json" % sheet) as JSON).data
	_columns = info["columns"]
	_anims = info["animations"]
	hframes = _columns
	vframes = DIRECTIONS
	var half: float = info["frame_size"] / 2.0
	offset = Vector2(half - info["origin"][0], info["origin"][1] - half)
	play("idle")


func play(new_anim: String, restart := false) -> void:
	if new_anim == anim and not restart:
		return
	anim = new_anim
	_time = 0.0
	_done = false


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var view := camera.global_basis
	var row := direction_row(facing, view)
	var clip: Dictionary = _anims[anim]
	_time += delta
	var step := int(_time * clip["fps"])
	if clip["loop"]:
		step %= int(clip["frames"])
	elif step >= clip["frames"]:
		step = int(clip["frames"]) - 1
		if not _done:
			_done = true
			finished.emit(anim)
	frame = row * _columns + int(clip["start"]) + step

	var local := view.inverse() * (get_parent() as Node3D).global_position
	var grid := CameraRig.PIXELS_PER_UNIT
	local.x = roundf(local.x * grid) / grid
	local.y = roundf(local.y * grid) / grid
	local.z += depth_bias
	global_transform = Transform3D(view, view * local)


## Row 0 faces the camera, row 2 faces screen right, row 4 faces away, row 6 faces screen left.
static func direction_row(facing_dir: Vector3, view: Basis) -> int:
	var right := view.x
	var toward := Vector3(view.z.x, 0, view.z.z).normalized()
	var angle := atan2(facing_dir.dot(right), facing_dir.dot(toward))
	return posmod(roundi(angle / (TAU / DIRECTIONS)), DIRECTIONS)


## Turn the sprite solid white for a moment.
func flash(colour := Color(9, 9, 9), seconds := 0.09) -> void:
	modulate = colour
	var tween := create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(self, "modulate", Color.WHITE, 0.05)


## Leave a fading copy behind, used for dodging.
func leave_ghost(colour := Color(0.45, 0.8, 1.0, 0.6)) -> void:
	var ghost := Sprite3D.new()
	for property in ["texture", "hframes", "vframes", "frame", "offset", "pixel_size"]:
		ghost.set(property, get(property))
	ghost.texture_filter = texture_filter
	ghost.cast_shadow = cast_shadow
	ghost.modulate = colour
	get_parent().get_parent().add_child(ghost)
	ghost.global_transform = global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tween.tween_callback(ghost.queue_free)
