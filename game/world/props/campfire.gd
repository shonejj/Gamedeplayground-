extends Interactable
## Rest here: heal, eat, save, and bring the enemies back.

@onready var _light: OmniLight3D = $Light


func _process(_delta: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	_light.light_energy = 2.2 + sin(time * 9.0) * 0.18 + sin(time * 23.0) * 0.12


func prompt_text() -> String:
	return "Rest"


func interact(player: Player) -> void:
	player.rest(global_position + Vector3(0, 0.1, 1.3))
	Game.checkpoint = player.spawn_point
	var saved := Game.save_game()
	Game.rested.emit()
	Sfx.play("rest", 0.0)
	Game.toast.emit("Rested. Progress saved." if saved else "Rested, but saving failed.")
