class_name Player
extends Fighter
## The hero: run, jump, dodge and attack, with stamina and hunger.

signal stamina_changed(stamina: float, max_stamina: float)
signal hunger_changed(hunger: float, max_hunger: float)
signal prompt_changed(text: String)

enum State { MOVE, DODGE, ATTACK, DEAD }

static var now: Player  # the one in the running level

@export_group("Movement")
@export var speed := 5.2
@export var acceleration := 45.0
@export var air_acceleration := 28.0
@export var jump_velocity := 9.0
@export var double_jump_velocity := 8.6
@export var coyote_time := 0.1
@export var jump_buffer := 0.12

@export_group("Combat")
@export var damage := 1.0
@export var reach := 1.6
@export var max_stamina := 100.0
@export var attack_cost := 14.0
@export var dodge_cost := 24.0
@export var dodge_speed := 11.0
@export var dodge_time := 0.28
@export var stamina_regen := 42.0

@export_group("Survival")
@export var max_hunger := 100.0
## Seconds for a full stomach to run empty.
@export var hunger_lasts := 480.0

var state := State.MOVE
var stamina := 100.0
var hunger := 100.0
var facing := Vector3.BACK
var spawn_point := Vector3.ZERO
## Last place with solid ground all around, used after falling into a pit.
var safe_spot := Vector3.ZERO

var _state_time := 0.0
var _since_floor := 0.0
var _jump_wanted := 0.0
var _air_jump_ready := false
var _regen_delay := 0.0
var _hurt_time := 0.0
var _swing_landed := false
var _run := Vector3.ZERO
var _ghost_time := 0.0
var _was_airborne := false
var _nearby: Interactable


func _ready() -> void:
	super()
	now = self
	add_to_group("player")
	spawn_point = global_position
	safe_spot = global_position
	stamina = max_stamina
	hunger = max_hunger


func _physics_process(delta: float) -> void:
	_state_time += delta
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	_tick_needs(delta)
	match state:
		State.MOVE:
			_move_state(delta)
		State.DODGE:
			_dodge_state(delta)
		State.ATTACK:
			_attack_state(delta)
		State.DEAD:
			_run = Vector3.ZERO
	_move(_run + _side_on_pull(), delta)
	_after_move()
	if global_position.y < -7.0 and state != State.DEAD:
		_hurt_time = 0.0
		take_hit(1.0, global_position)
		_return_to_safety()


func can_be_hit() -> bool:
	return state != State.DODGE and _hurt_time <= 0.0


func is_busy() -> bool:
	return state != State.MOVE


## Rest at a campfire: heal, eat if hungry, and make it the place to wake up.
func rest(at: Vector3) -> void:
	while hunger < max_hunger - 20.0 and Game.spend("berry", 1):
		hunger = minf(hunger + 35.0, max_hunger)
	health = max_health
	stamina = max_stamina
	spawn_point = at
	health_changed.emit(health, max_health)
	hunger_changed.emit(hunger, max_hunger)


func respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
	knockback = Vector3.ZERO
	health = max_health
	stamina = max_stamina
	hunger = maxf(hunger, max_hunger * 0.5)
	_set_state(State.MOVE)
	health_changed.emit(health, max_health)
	hunger_changed.emit(hunger, max_hunger)


func _tick_needs(delta: float) -> void:
	hunger = maxf(hunger - max_hunger / hunger_lasts * delta, 0.0)
	hunger_changed.emit(hunger, max_hunger)
	_regen_delay = maxf(_regen_delay - delta, 0.0)
	if _regen_delay == 0.0 and stamina < max_stamina:
		# Hunger never kills, it only makes you tired.
		var rate := stamina_regen * (0.4 if hunger <= 0.0 else 1.0)
		stamina = minf(stamina + rate * delta, max_stamina)
	stamina_changed.emit(stamina, max_stamina)


func _use_stamina(cost: float) -> bool:
	# Like the games that inspired it: any stamina left is enough, and it may go down to zero.
	if stamina <= 0.0:
		return false
	stamina = maxf(stamina - cost, 0.0)
	_regen_delay = 0.45
	return true


func _input_direction() -> Vector3:
	if Game.talking:
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var zone := CameraRig.now.zone if CameraRig.now else null
	if zone and zone.side_on:
		input = Vector2(input.x, 0)
	return CameraRig.now.to_ground(input) if CameraRig.now else Vector3(input.x, 0, input.y)


func _move_state(delta: float) -> void:
	var wanted := _input_direction()
	var grip := acceleration if is_on_floor() else air_acceleration
	_run = _run.move_toward(wanted * speed, grip * delta)
	if wanted.length() > 0.1:
		facing = wanted.normalized()
	sprite.facing = facing
	if not is_on_floor():
		sprite.play("jump")
	elif wanted.length() > 0.1:
		sprite.play("walk")
	else:
		sprite.play("idle")
	_find_interactable()
	if Game.talking:
		return
	_handle_jump(delta)
	if Input.is_action_just_pressed("dodge") and _use_stamina(dodge_cost):
		if wanted.length() > 0.1:
			facing = wanted.normalized()
		_set_state(State.DODGE)
		Sfx.play("dodge")
	elif Input.is_action_just_pressed("attack") and _use_stamina(attack_cost):
		_start_attack()
	elif Input.is_action_just_pressed("interact") and _nearby:
		_nearby.interact(self)


func _handle_jump(delta: float) -> void:
	if is_on_floor():
		_since_floor = 0.0
		_air_jump_ready = Game.has_ability("double_jump")
	else:
		_since_floor += delta
	_jump_wanted = maxf(_jump_wanted - delta, 0.0)
	if Input.is_action_just_pressed("jump"):
		_jump_wanted = jump_buffer
	if _jump_wanted > 0.0:
		if _since_floor <= coyote_time:
			_jump(jump_velocity, "jump")
		elif _air_jump_ready:
			_air_jump_ready = false
			_jump(double_jump_velocity, "double_jump")
	# Let go early for a short hop.
	if Input.is_action_just_released("jump") and velocity.y > 3.5:
		velocity.y = 3.5


func _jump(upward: float, sound: String) -> void:
	velocity.y = upward
	_jump_wanted = 0.0
	_since_floor = INF
	sprite.play("jump", true)
	Sfx.play(sound)
	Effects.puff(self, global_position)


func _dodge_state(delta: float) -> void:
	_run = facing * dodge_speed * (1.0 - 0.5 * _state_time / dodge_time)
	sprite.facing = facing
	sprite.play("jump")
	_ghost_time -= delta
	if _ghost_time <= 0.0:
		_ghost_time = 0.05
		sprite.leave_ghost()
	if _state_time >= dodge_time:
		_set_state(State.MOVE)


func _start_attack() -> void:
	_set_state(State.ATTACK)
	_swing_landed = false
	sprite.play("attack", true)
	Sfx.play("swing")
	Effects.slash(self, global_position + Vector3.UP * 0.6 + facing * 0.5, facing)


func _attack_state(delta: float) -> void:
	# A small step forward sells the swing.
	var step := facing * (3.0 if _state_time < 0.12 else 0.0)
	_run = _run.move_toward(step, acceleration * delta)
	if _state_time >= 0.08 and not _swing_landed:
		_swing_landed = true
		_hit_enemies()
	if _state_time >= 0.34:
		_set_state(State.MOVE)


func _hit_enemies() -> void:
	var landed := false
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var to_enemy := enemy.global_position - global_position
		var gap := Vector2(to_enemy.x, to_enemy.z).length() - enemy.body_radius
		var in_front := Vector3(to_enemy.x, 0, to_enemy.z).normalized().dot(facing) > 0.25
		if gap < reach and absf(to_enemy.y) < 1.5 and (in_front or gap < 0.2):
			landed = enemy.take_hit(damage, global_position) or landed
	if landed:
		Sfx.play("hit")
		Game.hit_stop()
		Game.shake(0.45)


func _after_move() -> void:
	if is_on_floor() and _was_airborne:
		Sfx.play("land")
		Effects.puff(self, global_position)
	_was_airborne = not is_on_floor()
	if is_on_floor() and _is_safe_here():
		safe_spot = global_position


## In side-on areas, glide onto the plane through the middle of the zone.
func _side_on_pull() -> Vector3:
	var zone := CameraRig.now.zone if CameraRig.now else null
	if zone == null or not zone.side_on or state == State.DEAD:
		return Vector3.ZERO
	var depth_axis := Basis(Vector3.UP, deg_to_rad(zone.yaw)).z
	var off_plane := (global_position - zone.global_position).dot(depth_axis)
	return -depth_axis * clampf(off_plane * 10.0, -6.0, 6.0)


func _find_interactable() -> void:
	var best: Interactable = null
	var best_gap := INF
	for thing: Interactable in get_tree().get_nodes_in_group("interactables"):
		var gap := global_position.distance_to(thing.global_position)
		if gap < thing.reach and gap < best_gap and thing.prompt_text() != "":
			best = thing
			best_gap = gap
	_nearby = best
	prompt_changed.emit(best.prompt_text() if best and not Game.talking else "")


func _return_to_safety() -> void:
	global_position = safe_spot
	velocity = Vector3.ZERO
	knockback = Vector3.ZERO
	_run = Vector3.ZERO


func _is_safe_here() -> bool:
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if ray_down(global_position + side * 0.7 + Vector3.UP * 0.3, 1.0).is_empty():
			return false
	return true


func _on_hurt() -> void:
	_hurt_time = 0.7
	Sfx.play("hurt")
	Game.shake(0.6)
	Game.hit_stop(0.08)


func _on_died() -> void:
	Sfx.play("hurt")
	Game.shake(1.0)
	prompt_changed.emit("")
	_set_state(State.DEAD)


func _set_state(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
