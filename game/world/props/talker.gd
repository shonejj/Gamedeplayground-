extends Interactable
## A character or sign with something to say.

@export var speaker := "Elder"
@export_multiline var first_talk := ""
@export_multiline var later_talk := ""
@export var flag := ""


func prompt_text() -> String:
	return "Talk"


func interact(player: Player) -> void:
	var gap := player.global_position - global_position
	($Sprite as DirectionalSprite).facing = Vector3(gap.x, 0, gap.z).normalized()
	var again := later_talk != "" and flag != "" and Game.has_flag(flag)
	Game.talk.emit(speaker, (later_talk if again else first_talk).split("\n", false))
	if flag != "":
		Game.set_flag(flag)
