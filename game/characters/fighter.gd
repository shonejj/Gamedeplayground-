class_name Fighter
extends CharacterBody3D
## Shared by the player and enemies: health, being hit, knockback, gravity and a ground shadow.

signal health_changed(health: float, max_health: float)
signal died

const GRAVITY := 24.0
const SHADOW := preload("res://assets/textures/shadow.png")

@export var max_health := 5.0

var health := 0.0
var knockback := Vector3.ZERO

var _shadow: Sprite3D

@onready var sprite: DirectionalSprite = $Sprite


func _ready() -> void:
	health = max_health
	_shadow = Sprite3D.new()
	_shadow.texture = SHADOW
	_shadow.axis = Vector3.AXIS_Y
	_shadow.pixel_size = 1.0 / CameraRig.PIXELS_PER_UNIT
	_shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)


func is_alive() -> bool:
	return health > 0.0


## Returns true when the hit lands. Override [method can_be_hit] to dodge or block.
func take_hit(damage: float, from: Vector3, push := 6.0) -> bool:
	if not is_alive() or not can_be_hit():
		return false
	health = maxf(health - damage, 0.0)
	var away := global_position - from
	away.y = 0.0
	knockback = away.normalized() * push
	sprite.flash()
	health_changed.emit(health, max_health)
	if is_alive():
		_on_hurt()
	else:
		died.emit()
		_on_died()
	return true


func can_be_hit() -> bool:
	return true


func _on_hurt() -> void:
	pass


func _on_died() -> void:
	pass


## Apply gravity and knockback on top of the wanted ground speed, then move.
func _move(ground_velocity: Vector3, delta: float) -> void:
	knockback = knockback.move_toward(Vector3.ZERO, 30.0 * delta)
	velocity.x = ground_velocity.x + knockback.x
	velocity.z = ground_velocity.z + knockback.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	_place_shadow()


func _place_shadow() -> void:
	var floor_hit := ray_down(global_position + Vector3.UP * 0.3, 12.0)
	_shadow.visible = not floor_hit.is_empty() and is_alive()
	if _shadow.visible:
		_shadow.global_position = floor_hit["position"] + Vector3.UP * 0.02
		var height: float = global_position.y - floor_hit["position"].y
		_shadow.scale = Vector3.ONE * clampf(1.0 - height * 0.15, 0.4, 1.0)


func ray_down(from: Vector3, length: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * length)
	query.collision_mask = Layers.WORLD
	return get_world_3d().direct_space_state.intersect_ray(query)
