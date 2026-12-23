extends Sprite3D
## Magic bolt that follows its target.

const SPEED := 13.0

var _target: Enemy
var _damage := 1.0


func launch(at: Enemy, damage: float) -> void:
	_target = at
	_damage = damage


func _process(delta: float) -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		queue_free()
		return
	var goal := _target.global_position + Vector3.UP * 0.3
	global_position = global_position.move_toward(goal, SPEED * delta)
	if global_position.distance_to(goal) < 0.15:
		_target.take_hit(_damage, global_position, 0.0)
		queue_free()
