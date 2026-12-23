class_name DefenceArena
extends Node3D
## Tower-defence area: keep the beacon alight through every wave.
##
## Route = the children of $Route in order. Waves = how many enemies come in each one.

signal finished(won: bool)

@export var enemy: PackedScene
@export var waves := PackedInt32Array([4, 6, 9])
@export var spawn_gap := 1.1
@export var beacon_health := 5
@export var won_flag := "beacon_lit"

var running := false
var wave := 0
var beacon_left := 0

var _left_to_spawn := 0
var _alive := 0
var _timer := 0.0


func _process(delta: float) -> void:
	if not running:
		return
	_timer -= delta
	if _left_to_spawn > 0 and _timer <= 0.0:
		_timer = spawn_gap
		_spawn()
	elif _left_to_spawn == 0 and _alive == 0:
		if wave == waves.size():
			_finish(true)
		else:
			_start_wave()


func start() -> void:
	if running:
		return
	running = true
	wave = 0
	beacon_left = beacon_health
	_start_wave()


func _start_wave() -> void:
	wave += 1
	_left_to_spawn = waves[wave - 1]
	_timer = 2.0
	Sfx.play("wave", 0.0)
	Game.toast.emit("Wave %d of %d" % [wave, waves.size()])


func _spawn() -> void:
	_left_to_spawn -= 1
	_alive += 1
	var creep: Enemy = enemy.instantiate()
	var points := PackedVector3Array()
	for point: Node3D in $Route.get_children():
		points.append(point.global_position)
	creep.position = to_local(points[0])
	creep.route = points.slice(1)
	creep.scrap = 1
	creep.reached_goal.connect(_on_beacon_hit)
	creep.tree_exited.connect(func() -> void: _alive -= 1)
	add_child(creep)


func _on_beacon_hit() -> void:
	if not running:
		return
	beacon_left -= 1
	Sfx.play("hurt")
	Game.shake(0.5)
	Game.toast.emit("The beacon is hit! %d left" % beacon_left)
	if beacon_left <= 0:
		_finish(false)


func _finish(won: bool) -> void:
	running = false
	_left_to_spawn = 0
	for creep: Enemy in get_children().filter(func(n: Node) -> bool: return n is Enemy):
		creep.queue_free()
	if won:
		Game.set_flag(won_flag)
		Game.give("scrap", 5)
		Sfx.play("power_up", 0.0)
	Game.toast.emit("The beacon burns bright!" if won else "The beacon went dark. Try again.")
	finished.emit(won)
