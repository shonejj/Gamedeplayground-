class_name Interactable
extends Node3D
## Anything the player can walk up to and use. Extend it and override the two methods.

@export var reach := 1.8


func _enter_tree() -> void:
	add_to_group("interactables")


## What the button does right now. Return "" when there is nothing to do.
func prompt_text() -> String:
	return ""


func interact(_player: Player) -> void:
	pass
