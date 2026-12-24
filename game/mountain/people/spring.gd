class_name Spring
extends RefCounted
## A weight on a spring. Gives bodies, wings and cabins their soft, late movements.

var at := Vector3.ZERO
var speed := Vector3.ZERO

var _pull: float
var _brake: float


## rate: how quick it swings, in radians per second. calm: 1 never overshoots, 0 swings forever.
func _init(rate: float, calm: float) -> void:
	_pull = rate * rate
	_brake = 2.0 * rate * calm


## push: how hard it is being shaken, as an acceleration.
func step(delta: float, push := Vector3.ZERO, goal := Vector3.ZERO) -> Vector3:
	var steps := ceili(delta * 120.0)
	var t := delta / maxf(steps, 1.0)
	for i in steps:
		speed += ((goal - at) * _pull - speed * _brake + push) * t
		at += speed * t
	return at


func rest() -> void:
	at = Vector3.ZERO
	speed = Vector3.ZERO
