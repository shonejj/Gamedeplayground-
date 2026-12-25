class_name Thing
extends RefCounted
## Something the player can do something with: where it is, how close to come, one short word for
## the button, and what happens.

var id: String
var at: Vector3
var reach := 2.6  # metres
var verb: String
var act: Callable
## Optional: whether it can be used just now.
var can := Callable()
var rank := 0


func _init(name: String, where: Vector3, word: String, happens: Callable) -> void:
	id = name
	at = where
	verb = word
	act = happens


func is_open() -> bool:
	return not can.is_valid() or bool(can.call())
