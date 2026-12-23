class_name Level
extends Node3D
## Starts the player at the last campfire and handles dying.

const PICKUP := preload("res://world/pickup.tscn")

var _dropped: Pickup

@onready var _player: Player = $Player


func _ready() -> void:
	if Game.checkpoint.is_finite():
		_player.global_position = Game.checkpoint
		_player.spawn_point = Game.checkpoint
	($CameraRig as CameraRig).snap_to_target()
	_player.died.connect(_on_player_died)


func _on_player_died() -> void:
	Game.toast.emit("You fell...")
	_drop_scrap(_player.safe_spot)
	await get_tree().create_timer(1.6).timeout
	_player.respawn()
	Game.rested.emit()
	if is_instance_valid(_dropped):
		Game.toast.emit("Your scrap waits where you fell")


## Lose what you carry, with one chance to walk back and get it.
func _drop_scrap(at: Vector3) -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
		_dropped = null
	var amount := Game.count("scrap")
	if amount == 0:
		return
	Game.spend("scrap", amount)
	_dropped = PICKUP.instantiate()
	_dropped.amount = amount
	_dropped.position = at
	_dropped.wait_for_player_to_leave = true
	add_child(_dropped)
