extends "res://tests/tour.gd"
## Films one scene of the real game. tools/film.sh runs them all and joins them.
##   tests/film.tscn --write-movie out.avi --fixed-fps 30 -- <scene>


func _ready() -> void:
	Journey.save_path = "user://film_%d.json" % OS.get_process_id()
	RenderingServer.render_loop_enabled = false
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_rider = _game.rider
	_game.get_node("Quality").set_process(false)
	Journey.settings.music = false
	_game.apply_settings()
	await call("_film_" + OS.get_cmdline_user_args()[0])
	DirAccess.remove_absolute(Journey.save_path)
	get_tree().quit()


## Everything before this is cut away.
func _action() -> void:
	RenderingServer.render_loop_enabled = true
	print("ACTION ", Engine.get_process_frames() + 2)


func _steer_to(goal: Vector2) -> void:
	var way := goal - Vector2(_rider.position.x, _rider.position.z)
	var stick := Vector3(way.x, 0.0, way.y).normalized().rotated(Vector3.UP, -_rider.view_yaw)
	var amounts := {
		"move_left": -stick.x, "move_right": stick.x, "move_up": -stick.z, "move_down": stick.z
	}
	for action: String in amounts:
		if amounts[action] > 0.0:
			Input.action_press(action, amounts[action])
		else:
			Input.action_release(action)


## Ski along a run, swinging from side to side.
func _ski_along(run: String, seconds: float, swing: float) -> void:
	var line: Array = Land.places.runs[run]
	for tick in int(seconds * 10.0):
		var nearest := 0
		for i in line.size():
			var away := _rider.position.distance_squared_to(Land.vec(line[i]))
			if away < _rider.position.distance_squared_to(Land.vec(line[nearest])):
				nearest = i
		var goal := Land.vec(line[mini(nearest + 3, line.size() - 1)])
		var way := (goal - Land.vec(line[nearest])).normalized()
		goal += way.cross(Vector3.UP) * sin(tick * 0.16) * swing
		_steer_to(Vector2(goal.x, goal.z))
		await _wait(0.1)


func _film_title() -> void:
	await _wait(0.5)
	_action()
	await _wait(2.6)
	_quick_start()
	_game.camera.closeness = 0.0
	create_tween().tween_property(_game.camera, "closeness", 1.0, 2.6).set_trans(Tween.TRANS_SINE)
	await _wait(3.4)


func _film_gondola() -> void:
	_quick_start()
	var lift := _game.lifts[0]
	_rider.place(lift._stop_spots[0] - lift._side * 5.0, 0.0)
	_game.camera.snap()
	_game.hud.ride_wanted.emit(true)
	for i in 400:
		await _wait(0.05)
		var next := INF
		for car in lift._count:
			var place := lift._place_of(car)
			if place.y > 0.0:
				next = minf(next, absf(lift._stops[0] - place.x))
		if next < 22.0:
			break
	_action()
	await _wait(3.0)
	Input.action_press("tuck")
	await _wait(4.2)


func _film_ski() -> void:
	_quick_start()
	var spot := _on_run("Long Ribbon", 0.27)
	_put(spot[0], spot[1], 15.0)
	await _ski_along("Long Ribbon", 0.4, 0.0)
	_action()
	await _ski_along("Long Ribbon", 2.4, 10.0)
	Input.action_press("trick")
	await _ski_along("Long Ribbon", 2.4, 22.0)
	Input.action_release("trick")
	await _ski_along("Long Ribbon", 1.6, 4.0)
	await _press("jump")
	_release()
	Input.action_press("trick")
	Input.action_press("move_right")
	await _wait(0.85)
	_release()
	await _ski_along("Long Ribbon", 1.6, 4.0)


func _film_glide() -> void:
	_quick_start()
	var line: Array = Land.places.rings[0]
	var first := Land.vec(line[0])
	var second := Land.vec(line[1])
	var back := ((first - second) * Vector3(1, 0, 1)).normalized() * 42.0
	var from := first + back
	_put(Vector2(from.x, from.z), Vector2(first.x, first.z), 15.0, 30.0)
	_rider.position.y = first.y + 16.0
	_rider._before = _rider.position
	_game.camera.snap()
	await _wait(0.1)
	_action()
	await _wait(0.9)
	await _press("jump")
	for ring: Array in line.slice(0, 6):
		var spot := Land.vec(ring)
		for i in 40:
			_steer_to(Vector2(spot.x, spot.z))
			await _wait(0.1)
			var flat := Vector2(spot.x - _rider.position.x, spot.z - _rider.position.z)
			if flat.length() < 6.0:
				break
	_release()
	await _wait(1.0)


func _film_landing() -> void:
	_quick_start()
	_put(Vector2(-108, 706), Vector2(-62, 778), 14.0, 17.0)
	await _press("jump")
	_action()
	for i in 80:
		_steer_to(Vector2(-62, 780))
		await _wait(0.1)
		if _rider.state == Rider.State.WALK or _rider.state == Rider.State.SKI:
			break
	for i in 30:
		if "village" in Journey.flags:
			break
		_steer_to(Vector2(-60, 782))
		await _wait(0.1)
	_release()
	await _wait(2.6)


func _film_summit() -> void:
	_quick_start()
	var flag := Vector2(-170, -640)
	_put(flag + Vector2(-14, 22), flag)
	_action()
	for i in 64:
		if _rider.position.distance_to(Vector3(flag.x, _rider.position.y, flag.y)) > 3.0:
			_steer_to(flag)
		else:
			_release()
		await _wait(0.1)
