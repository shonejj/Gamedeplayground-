class_name Enemy
extends Fighter
## Ground enemy with a readable attack: notice, chase, wind up, lunge, recover.
##
## Given a [member route] it ignores all that and walks to the end of it instead, which is how the
## tower-defence waves use the same enemy.

signal reached_goal

enum State { IDLE, CHASE, WINDUP, LUNGE, RECOVER, MARCH }

@export var speed := 2.4
@export var damage := 1.0
@export var sight := 6.0
@export var attack_range := 2.0
@export var lunge_speed := 7.5
@export var windup_time := 0.55
@export var recover_time := 0.8
@export var body_radius := 0.4
@export var scrap := 1

var state := State.IDLE
var route := PackedVector3Array()

var _state_time := 0.0
var _heading := Vector3.BACK
var _has_hit := false


func _ready() -> void:
	super()
	add_to_group("enemies")
	if not route.is_empty():
		state = State.MARCH


func _physics_process(delta: float) -> void:
	_state_time += delta
	var ground := Vector3.ZERO
	match state:
		State.IDLE:
			sprite.play("idle")
			if _can_see_player():
				_set_state(State.CHASE)
		State.CHASE:
			ground = _chase()
		State.WINDUP:
			sprite.play("windup")
			if _state_time >= windup_time:
				_has_hit = false
				_set_state(State.LUNGE)
				sprite.play("attack", true)
		State.LUNGE:
			ground = _lunge()
		State.RECOVER:
			sprite.play("idle")
			if _state_time >= recover_time:
				_set_state(State.CHASE)
		State.MARCH:
			ground = _march()
	sprite.facing = _heading
	_move(ground, delta)
	if global_position.y < -12.0:
		queue_free()


func _chase() -> Vector3:
	var gap := _to_player()
	if not _can_see_player():
		_set_state(State.IDLE)
		return Vector3.ZERO
	_heading = gap.normalized()
	if gap.length() < attack_range:
		_set_state(State.WINDUP)
		return Vector3.ZERO
	if not _floor_ahead():
		sprite.play("idle")
		return Vector3.ZERO
	sprite.play("walk")
	return _heading * speed


func _lunge() -> Vector3:
	var player := Game.player
	var touching := _to_player().length() < body_radius + 0.55
	if not _has_hit and touching and absf(player.global_position.y - global_position.y) < 1.0:
		_has_hit = player.take_hit(damage, global_position, 9.0)
	if _state_time >= 0.3:
		_set_state(State.RECOVER)
	return _heading * lunge_speed if _floor_ahead() else Vector3.ZERO


func _march() -> Vector3:
	sprite.play("walk")
	var gap := route[0] - global_position
	gap.y = 0.0
	if gap.length() < 0.2:
		route.remove_at(0)
		if route.is_empty():
			reached_goal.emit()
			queue_free()
			return Vector3.ZERO
		gap = route[0] - global_position
		gap.y = 0.0
	_heading = gap.normalized()
	return _heading * speed


func _to_player() -> Vector3:
	var gap := Game.player.global_position - global_position
	gap.y = 0.0
	return gap


func _can_see_player() -> bool:
	var player := Game.player
	if player == null or not player.is_alive():
		return false
	return (
		_to_player().length() < sight and absf(player.global_position.y - global_position.y) < 2.5
	)


func _floor_ahead() -> bool:
	var ahead := global_position + _heading * (body_radius + 0.3) + Vector3.UP * 0.3
	return not ray_down(ahead, 1.2).is_empty()


func _on_hurt() -> void:
	Effects.sparks(self, global_position + Vector3.UP * 0.4)
	# A hit interrupts the wind-up, so good timing is rewarded.
	if state == State.WINDUP or state == State.LUNGE:
		_set_state(State.RECOVER)


func _on_died() -> void:
	Effects.sparks(self, global_position + Vector3.UP * 0.4, 14)
	Effects.puff(self, global_position)
	Game.give("scrap", scrap)
	queue_free()


func _set_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
