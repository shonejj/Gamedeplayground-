extends Interactable
## Berry bush. Grows back when you rest.

var _picked := false


func _ready() -> void:
	Game.rested.connect(func() -> void: _set_picked(false))


func prompt_text() -> String:
	return "" if _picked else "Pick berries"


func interact(_player: Player) -> void:
	_set_picked(true)
	Game.give("berry")
	Sfx.play("pickup")


func _set_picked(picked: bool) -> void:
	_picked = picked
	($Sprite as Sprite3D).modulate = Color(0.6, 0.65, 0.6) if picked else Color.WHITE
