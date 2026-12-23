extends Interactable
## Spend scrap to build a tower here, then again to make it shoot faster.

const COSTS: Array[int] = [2, 4, 6]
const SHOT := preload("res://world/defence/shot.tscn")

@export var shoot_range := 5.5
@export var damage := 1.0

var level := 0

var _reload := 0.0

@onready var _tower: DirectionalSprite = $Tower


func _ready() -> void:
	_tower.visible = false


func prompt_text() -> String:
	if level >= COSTS.size():
		return ""
	var word := "Build tower" if level == 0 else "Upgrade tower"
	return "%s (%d scrap)" % [word, COSTS[level]]


func interact(_player: Player) -> void:
	if not Game.spend("scrap", COSTS[level]):
		Game.toast.emit("Not enough scrap")
		return
	level += 1
	_tower.visible = true
	_tower.flash()
	Sfx.play("build")
	Effects.puff(self, global_position)


func _process(delta: float) -> void:
	_reload -= delta
	if level == 0 or _reload > 0.0:
		return
	var goal := _pick_target()
	if goal == null:
		return
	_reload = 1.5 / level
	_tower.play("attack", true)
	var shot: Node3D = SHOT.instantiate()
	get_tree().get_first_node_in_group("level").add_child(shot)
	shot.global_position = global_position + Vector3.UP * 1.7
	shot.call("launch", goal, damage)
	Sfx.play("shoot")


## The enemy furthest along the path, which is the one closest to the beacon.
func _pick_target() -> Enemy:
	var best: Enemy = null
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_alive() or enemy.state != Enemy.State.MARCH:
			continue
		if enemy.global_position.distance_to(global_position) > shoot_range:
			continue
		if best == null or enemy.route.size() < best.route.size():
			best = enemy
	return best
