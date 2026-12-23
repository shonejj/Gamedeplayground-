class_name Pickup
extends Node3D
## Something to walk into: "scrap", "berry", or "ability:<name>".

@export var item := "scrap"
@export var amount := 1
## Remembered in the save so it never comes back. Leave empty for things that respawn.
@export var once_flag := ""
@export var toast := ""

## Used for dropped scrap: only collect it once the player has walked away and come back.
var wait_for_player_to_leave := false

var _age := randf() * TAU

@onready var _picture: Sprite3D = $Picture


func _ready() -> void:
	if once_flag != "" and Game.has_flag(once_flag):
		queue_free()
	if item.begins_with("ability:"):
		_picture.modulate = Color(1.3, 1.2, 0.7)
	elif item == "berry":
		_picture.modulate = Color(1.6, 0.55, 0.5)
		_picture.scale = Vector3.ONE * 0.5
	else:
		_picture.scale = Vector3.ONE * 0.5


func _process(delta: float) -> void:
	_age += delta * 3.0
	_picture.position.y = 0.5 + sin(_age) * 0.1
	var player := Game.player
	if player and player.is_alive():
		var gap := player.global_position + Vector3.UP * 0.5 - global_position
		if gap.length() > 2.0:
			wait_for_player_to_leave = false
		elif gap.length() < 1.0 and not wait_for_player_to_leave:
			_collect()


func _collect() -> void:
	if item.begins_with("ability:"):
		Game.unlock(item.trim_prefix("ability:"))
		Sfx.play("power_up", 0.0)
		Game.shake(0.5)
	else:
		Game.give(item, amount)
		Sfx.play("pickup")
	Effects.sparks(self, global_position + Vector3.UP * 0.5, 10)
	if once_flag != "":
		Game.set_flag(once_flag)
	if toast != "":
		Game.toast.emit(toast)
	queue_free()
