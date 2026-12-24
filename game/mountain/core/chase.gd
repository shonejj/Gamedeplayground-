class_name Chase
extends RefCounted
## A number that runs after another one without ever moving in jerks: it speeds up and slows down
## gently, and gives the same curve on slow and on fast screens.

var at := 0.0
var speed := 0.0


func _init(start := 0.0) -> void:
	at = start


## time: about how many seconds it stays behind.
func step(goal: float, time: float, delta: float) -> float:
	var quick := 2.0 / time
	var x := quick * delta
	var left := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var off := at - goal
	var push := (speed + quick * off) * delta
	speed = (speed - quick * push) * left
	at = goal + (off + push) * left
	return at


func jump(to: float) -> void:
	at = to
	speed = 0.0
