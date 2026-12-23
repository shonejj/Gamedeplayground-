class_name Effects
## One-shot visual effects. The first argument is any node in the level.

const PUFF := preload("res://assets/textures/fx_puff.png")
const SLASH := preload("res://assets/textures/fx_slash.png")


static func puff(from: Node, at: Vector3) -> void:
	var fx := _flipbook(from, PUFF, 4, 0.28)
	fx.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fx.global_position = at + Vector3.UP * 0.15


## Crescent sword swing, turned to match the direction on screen.
static func slash(from: Node, at: Vector3, direction: Vector3) -> void:
	var view := from.get_viewport().get_camera_3d().global_basis
	var angle := atan2(direction.dot(view.y), direction.dot(view.x))
	angle = snappedf(angle, TAU / 8.0)
	var fx := _flipbook(from, SLASH, 4, 0.2)
	fx.no_depth_test = true
	fx.render_priority = 5
	fx.global_transform = Transform3D(view * Basis(Vector3.BACK, angle), at + view.z)


static func sparks(from: Node, at: Vector3, amount := 7) -> void:
	var fx := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (3.0 / CameraRig.PIXELS_PER_UNIT)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.albedo_color = Color("f2d3ab")
	quad.material = paint
	fx.mesh = quad
	fx.amount = amount
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.lifetime = 0.45
	fx.direction = Vector3.UP
	fx.spread = 80.0
	fx.initial_velocity_min = 2.5
	fx.initial_velocity_max = 5.0
	fx.gravity = Vector3.DOWN * 14.0
	fx.finished.connect(fx.queue_free)
	_home(from).add_child(fx)
	fx.global_position = at
	fx.emitting = true


static func _flipbook(from: Node, texture: Texture2D, frames: int, seconds: float) -> Sprite3D:
	var fx := Sprite3D.new()
	fx.texture = texture
	fx.hframes = frames
	fx.pixel_size = 1.0 / CameraRig.PIXELS_PER_UNIT
	fx.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fx.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_home(from).add_child(fx)
	var tween := fx.create_tween()
	tween.tween_property(fx, "frame", frames - 1, seconds)
	tween.tween_callback(fx.queue_free)
	return fx


# Effects belong to the level, so they survive when the thing that made them is removed.
static func _home(from: Node) -> Node:
	return from.get_tree().get_first_node_in_group("level")
