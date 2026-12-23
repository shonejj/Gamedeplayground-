class_name EnemySpawn
extends Marker3D
## Marks where an enemy lives. It comes back when the player rests, like in souls-like games.

@export var enemy: PackedScene
## Set this for bosses: once beaten, they stay gone.
@export var once_flag := ""
@export var defeat_toast := ""

var _living: Enemy


func _ready() -> void:
	Game.rested.connect(spawn)
	spawn.call_deferred()


func spawn() -> void:
	if is_instance_valid(_living):
		_living.queue_free()
	if once_flag != "" and Game.has_flag(once_flag):
		return
	_living = enemy.instantiate()
	add_child(_living)
	_living.died.connect(_on_died)


func _on_died() -> void:
	if once_flag != "":
		Game.set_flag(once_flag)
	if defeat_toast != "":
		Game.toast.emit(defeat_toast)
