extends Node
## Plays the game with simulated button presses and checks the rules still hold.
## Run with tools/check.sh. Pass a name after "--" to run only matching tests.

const FPS := 60
const SLIME_HOME := Vector3(6, 0, -10.5)

var _failed := 0
var _checks := 0
var _main: Node


func _ready() -> void:
	seed(1)
	var filter := ""
	if not OS.get_cmdline_user_args().is_empty():
		filter = OS.get_cmdline_user_args()[0]
	Game.save_path = "user://test_save_%d.json" % OS.get_process_id()
	for method: Dictionary in get_method_list():
		var test: String = method["name"]
		if test.begins_with("test_") and (filter == "" or filter in test):
			await _restart()
			await call(test)
	Game.delete_save()
	_check(_checks > 0, "at least one test ran")
	print("PLAY_TEST %s: %d checks, %d failed" % ["FAIL" if _failed else "OK", _checks, _failed])
	get_tree().quit(1 if _failed else 0)


func test_walks_relative_to_camera() -> void:
	var start := Game.player.global_position
	await _hold(["move_right"], 0.5)
	var moved := Game.player.global_position - start
	var right := Game.camera_rig.camera.global_basis.x
	_check(moved.length() > 1.5, "walks at least 1.5 m in half a second")
	_check(moved.normalized().dot(right) > 0.98, "pressing right moves right on screen")


func test_turning_the_camera() -> void:
	_check(absf(Game.camera_rig.yaw - 45.0) < 1.0, "camp uses the iso angle")
	await _tap("camera_right")
	await _wait(1.5)
	_check(absf(Game.camera_rig.yaw - 90.0) < 1.0, "camera turns 45 degrees")
	var start := Game.player.global_position
	await _hold(["move_right"], 0.4)
	var moved := (Game.player.global_position - start).normalized()
	_check(moved.dot(Vector3.FORWARD) > 0.95, "controls follow the turned camera")


func test_camp_is_safe() -> void:
	await _wait(6.0)
	_check(Game.player.health == Game.player.max_health, "nothing attacks at the camp")


func test_sprite_rows() -> void:
	var view := Basis.from_euler(Vector3(deg_to_rad(-30), deg_to_rad(45), 0))
	var toward := Vector3(view.z.x, 0, view.z.z).normalized()
	_check(DirectionalSprite.direction_row(toward, view) == 0, "row 0 faces the camera")
	_check(DirectionalSprite.direction_row(view.x, view) == 2, "row 2 faces screen right")
	_check(DirectionalSprite.direction_row(-toward, view) == 4, "row 4 faces away")
	_check(DirectionalSprite.direction_row(-view.x, view) == 6, "row 6 faces screen left")


func test_every_area_has_its_view() -> void:
	var expected := {
		"Beacon Field": [Vector3(0, 0.1, -18), 0.0, 50.0],
		"Old Ramparts": [Vector3(10, 0.1, 0), 0.0, 12.0],
		"Throne of Moss": [Vector3(36, 5.7, 3), 30.0, 36.0],
	}
	for title: String in expected:
		await _place(expected[title][0])
		await _wait(1.2)
		var rig := Game.camera_rig
		_check(rig.zone.title == title, "entered %s" % title)
		_check(absf(rig.yaw - expected[title][1]) < 1.0, "%s yaw" % title)
		_check(absf(rig.pitch - expected[title][2]) < 1.0, "%s pitch" % title)


func test_side_on_keeps_player_on_the_plane() -> void:
	await _place(Vector3(10, 0.1, 2.0))
	await _hold(["move_up"], 1.0)
	_check(absf(Game.player.global_position.z) < 0.1, "slides onto the platforming plane")


func test_jump_and_ability_gate() -> void:
	await _place(Vector3(26, 3.05, 0))
	var single := await _jump_height()
	_check(single > 1.5 and single < 1.9, "single jump is about 1.7 m (%.2f)" % single)
	await _double_jump_right()
	_check(Game.player.global_position.y < 5.0, "high wall blocks a single jump")
	Game.unlock("double_jump")
	await _place(Vector3(26, 3.05, 0))
	await _double_jump_right()
	_check(Game.player.global_position.y > 5.5, "double jump clears the high wall")


func test_ramparts_can_be_climbed() -> void:
	await _place(Vector3(12.0, 0.05, 0))
	await _leap("move_right", 0.7)
	_check(_standing_at(0.8), "start to first plank")
	await _place(Vector3(17.7, 0.85, 0))
	await _leap("move_right", 0.7)
	_check(_standing_at(1.9), "first plank to second plank")
	await _place(Vector3(19.4, 1.95, 0))
	await _leap("move_left", 0.62)
	await _hold(["move_left"], 0.15)
	_check(_standing_at(3.5), "second plank up to the orb ledge")
	_check(Game.has_ability("double_jump"), "the orb teaches the double jump")
	await _place(Vector3(21.5, 1.95, 0))
	await _leap("move_right", 0.6)
	_check(_standing_at(3.0), "second plank to the rampart")


func test_dodge() -> void:
	var player := Game.player
	await _hold(["move_down"], 0.1)
	await _tap("dodge")
	_check(player.state == Player.State.DODGE, "dodge starts")
	_check(player.stamina < player.max_stamina, "dodge costs stamina")
	_check(not player.take_hit(1.0, Vector3.ZERO), "cannot be hit while dodging")
	await _wait(0.6)
	_check(player.take_hit(1.0, Vector3.ZERO), "can be hit afterwards")
	await _wait(2.5)
	_check(is_equal_approx(player.stamina, player.max_stamina), "stamina comes back")
	player.stamina = 0.0
	player._regen_delay = 1.0
	await _tap("dodge")
	_check(player.state == Player.State.MOVE, "no dodge without stamina")


func test_fighting_a_slime() -> void:
	var slime := _enemy_near(SLIME_HOME)
	_check(slime != null, "a slime lives in the field")
	await _place(slime.global_position + Vector3(-1.4, 0, 0))
	await _wait(0.2)
	var health := Game.player.health
	await _wait(2.5)
	_check(Game.player.health < health, "slimes hurt a player who stands still")
	var scrap := Game.count("scrap")
	for i in 12:
		if not is_instance_valid(slime):
			break
		var gap := slime.global_position - Game.player.global_position
		Game.player.facing = Vector3(gap.x, 0, gap.z).normalized()
		await _tap("attack")
		await _wait(0.45)
	_check(not is_instance_valid(slime), "attacks defeat the slime")
	_check(Game.count("scrap") > scrap, "slimes drop scrap")


func test_boss_can_be_beaten_and_stays_beaten() -> void:
	await _place(Vector3(38, 5.65, 0))
	await _wait(0.5)
	var king := _enemy_near(Vector3(42.5, 5.7, 0))
	_check(king != null and king.max_health > 10.0, "the king waits in the throne room")
	var player := Game.player
	for i in 90 * FPS / 4:
		if not is_instance_valid(king) or not player.is_alive():
			break
		# Play like a careful person: dodge the lunge sideways, hit while the king recovers.
		var gap := king.global_position - player.global_position
		gap.y = 0.0
		player.facing = gap.normalized()
		if king.state == Enemy.State.LUNGE and player.state == Player.State.MOVE:
			player.facing = gap.normalized().rotated(Vector3.UP, PI / 2)
			await _tap("dodge")
		elif king.state != Enemy.State.LUNGE and gap.length() < 2.2 and player.stamina > 45.0:
			await _tap("attack")
		else:
			await _wait(4.0 / FPS)
	_check(not is_instance_valid(king), "careful play beats the king")
	_check(player.is_alive(), "and survives")
	_check(Game.has_flag("slime_king"), "the win is remembered")
	Game.rested.emit()
	await _wait(0.3)
	_check(_enemy_near(Vector3(42.5, 5.7, 0)) == null, "resting does not bring the king back")


func test_resting() -> void:
	var slime := _enemy_near(SLIME_HOME)
	slime.take_hit(99, Vector3.ZERO)
	Game.player.health = 1.0
	Game.player.hunger = 10.0
	Game.give("berry", 2)
	await _place(Vector3(1.0, 0.1, 1.0))
	await _wait(0.2)
	await _tap("interact")
	await _wait(0.3)
	_check(Game.player.health == Game.player.max_health, "resting heals")
	_check(Game.player.hunger > 50.0, "resting eats berries when hungry")
	_check(_enemy_near(SLIME_HOME) != null, "enemies return after resting")
	_check(FileAccess.file_exists(Game.save_path), "resting saves")


func test_dying_drops_scrap() -> void:
	Game.give("scrap", 7)
	await _place(Vector3(-4, 0.1, 5))
	await _wait(0.2)
	Game.player.take_hit(99, Vector3.ZERO)
	await _wait(2.2)
	_check(Game.player.is_alive(), "player returns")
	_check(Game.count("scrap") == 0, "carried scrap is lost")
	await _place(Vector3(-4, 0.1, 5))
	await _wait(0.2)
	_check(Game.count("scrap") == 7, "scrap can be picked up again")


func test_falling() -> void:
	await _place(Vector3(10, 0.1, 0))
	var health := Game.player.health
	Game.player.global_position = Vector3(14.6, -3, 0)
	await _wait(1.5)
	_check(Game.player.global_position.y > -0.5, "falling returns you to solid ground")
	_check(Game.player.health == health - 1.0, "falling costs one health")


func test_saving() -> void:
	Game.unlock("double_jump")
	Game.give("scrap", 4)
	Game.set_flag("met_elder")
	Game.checkpoint = Vector3(1, 2, 3)
	_check(Game.save_game(), "saves")
	Game.new_game()
	_check(Game.count("scrap") == 0, "new game is empty")
	_check(Game.load_game(), "loads")
	_check(Game.has_ability("double_jump") and Game.has_flag("met_elder"), "keeps progress")
	_check(Game.count("scrap") == 4, "keeps items")
	_check(Game.checkpoint == Vector3(1, 2, 3), "keeps the campfire")
	var file := FileAccess.open(Game.save_path, FileAccess.WRITE)
	file.store_string("[]")
	file.close()
	_check(not Game.load_game(), "a damaged save is refused, not a crash")


func test_talking() -> void:
	await _place(Vector3(-2, 0.1, -0.6))
	await _wait(0.2)
	await _tap("interact")
	_check(Game.talking, "the elder talks")
	var start := Game.player.global_position
	await _hold(["move_right"], 0.3)
	_check(Game.player.global_position.distance_to(start) < 0.3, "no walking while talking")
	for i in 4:
		await _tap("interact")
	await _wait(0.2)
	_check(not Game.talking, "the talk ends")
	_check(Game.has_flag("met_elder"), "the story remembers")


func test_defence_can_be_won() -> void:
	var arena: DefenceArena = _main.find_child("Defence", true, false)
	await _place(Vector3(0, 0.1, -26))
	Game.give("scrap", 100)
	for pad: Node in arena.get_children():
		if pad.name.begins_with("Pad"):
			for level in 3:
				pad.call("interact", Game.player)
	_check(Game.count("scrap") == 100 - 4 * 12, "towers cost scrap")
	arena.start()
	_check(await _defence_result(arena), "upgraded towers hold every wave")
	_check(Game.has_flag("beacon_lit"), "winning is remembered")


func test_defence_can_be_lost() -> void:
	var arena: DefenceArena = _main.find_child("Defence", true, false)
	await _place(Vector3(0, 0.1, -18))
	arena.start()
	_check(not await _defence_result(arena), "no towers means the beacon falls")
	_check(not Game.has_flag("beacon_lit"), "losing is not recorded as a win")
	_check(not arena.running, "the defence can be started again")


# --- helpers


func _restart() -> void:
	if _main:
		_main.free()
	Engine.time_scale = 1.0
	Game.new_game()
	Game.delete_save()
	_main = (load("res://main/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	await _wait(0.4)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAILED: ", what)


func _wait(seconds: float) -> void:
	for i in ceili(seconds * FPS):
		await get_tree().physics_frame


func _tap(action: String) -> void:
	Input.action_press(action)
	await _wait(2.0 / FPS)
	Input.action_release(action)
	await _wait(2.0 / FPS)


func _hold(actions: Array, seconds: float) -> void:
	for action: String in actions:
		Input.action_press(action)
	await _wait(seconds)
	for action: String in actions:
		Input.action_release(action)


func _place(at: Vector3) -> void:
	Game.player.global_position = at
	Game.player.velocity = Vector3.ZERO
	Game.player._run = Vector3.ZERO
	await _wait(0.15)


func _jump_height() -> float:
	var base := Game.player.global_position.y
	var top := base
	Input.action_press("jump")
	for i in FPS:
		await get_tree().physics_frame
		top = maxf(top, Game.player.global_position.y)
	Input.action_release("jump")
	return top - base


func _double_jump_right() -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	await _wait(0.36)
	Input.action_release("jump")
	await _wait(2.0 / FPS)
	Input.action_press("jump")
	await _wait(0.8)
	Input.action_release("jump")
	Input.action_release("move_right")
	await _wait(0.5)


func _leap(direction: String, seconds: float) -> void:
	await _hold([direction, "jump"], seconds)
	await _wait(0.5)


func _standing_at(height: float) -> bool:
	var player := Game.player
	return player.is_on_floor() and absf(player.global_position.y - height) < 0.1


func _enemy_near(at: Vector3) -> Enemy:
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_alive() and enemy.global_position.distance_to(at) < 4.0:
			return enemy
	return null


func _defence_result(arena: DefenceArena) -> bool:
	var result: Array[bool] = []
	arena.finished.connect(func(won: bool) -> void: result.append(won), CONNECT_ONE_SHOT)
	for i in 240 * FPS:
		if not result.is_empty():
			return result[0]
		await get_tree().physics_frame
	_check(false, "the defence should finish")
	return false
