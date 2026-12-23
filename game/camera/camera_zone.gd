@tool
class_name CameraZone
extends Area3D
## A box that changes the camera while the player is inside it.
##
## Every area picks its own view: iso for exploring, side-on for platforming,
## high for tower defence, close for fights.

@export var title := ""
@export var size := Vector3(10, 10, 10):
	set(value):
		size = value
		_update_shape()
## Turn around the world: 0 looks north (-Z), 45 is the classic iso corner.
@export_range(-180, 180, 1) var yaw := 45.0
## Tilt: 0 is level with the ground, 90 looks straight down.
@export_range(0, 89, 1) var pitch := 30.0
## Rows of game pixels on screen. Lower is closer.
@export_range(160, 720, 10) var view_lines := 360
## Lock the player to a flat plane through the middle of the box, like a 2D platformer.
@export var side_on := false
## Let the player turn the camera in 45 degree steps.
@export var can_rotate := true

var _shape: CollisionShape3D


func _ready() -> void:
	_update_shape()
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = Layers.PLAYER
	body_entered.connect(func(_body: Node3D) -> void: Game.camera_rig.enter_zone(self))
	body_exited.connect(func(_body: Node3D) -> void: Game.camera_rig.exit_zone(self))


func _update_shape() -> void:
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.shape = BoxShape3D.new()
		add_child(_shape)
	(_shape.shape as BoxShape3D).size = size
