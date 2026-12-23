extends Interactable
## Starts the defence.

@onready var _arena: DefenceArena = get_parent()


func prompt_text() -> String:
	return "" if _arena.running else "Light the beacon"


func interact(_player: Player) -> void:
	_arena.start()
