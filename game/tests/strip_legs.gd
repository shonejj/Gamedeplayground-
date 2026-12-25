extends "res://tests/strip.gd"
## Walking and climbing, eight moments of each.

const Legs := preload("res://tests/legs_test.gd")


func _climb_at(spot: Vector3) -> void:
	var form := _game.land.round_at(spot.x, spot.z)
	_put(Vector2(spot.x, spot.z), Vector2(spot.x + form.y, spot.z + form.z))
	_game.hud.visible = false
	print("  at ", spot, " slope ", rad_to_deg(atan(Vector2(form.y, form.z).length())))
	Input.action_press("move_up")
	if form.y * form.y + form.z * form.z < 1.5:
		return
	# The drawn wall can be some metres away from the height data.
	for i in 400:
		await get_tree().physics_frame
		if _rider.climbing and _game.body._fade <= 0.0:
			return


func _hang() -> void:
	Legs.hang(_game, Legs.wall(_game.land, 20.0))
	_game.hud.visible = false
	Input.action_press("move_up")


func _level(speed: float, far := 30.0) -> void:
	_put(Vector2(-60, 790), Vector2(-60 + far, 820))
	Input.action_press("move_up", 0.5 if speed < 3.0 else 1.0)
	_game.hud.visible = false


func _walk_side() -> void:
	_level(2.0)
	await _wait(1.0)
	await _eight("walk_side", 1.5, 4.2, 0.3, 0.08)


func _jog_side() -> void:
	_level(5.0)
	await _wait(1.0)
	await _eight("jog_side", 1.5, 4.6, 0.3, 0.05)


func _start_side() -> void:
	_level(0.0)
	Input.action_release("move_up")
	await _wait(0.6)
	Input.action_press("move_up")
	await _eight("start_side", 1.5, 4.6, 0.3, 0.05)


func _stop_side() -> void:
	_level(0.0)
	await _wait(1.0)
	Input.action_release("move_up")
	await _eight("stop_side", 1.5, 4.6, 0.3, 0.05)


func _rock() -> void:
	_hang()
	await _wait(1.0)
	await _eight("rock", 0.8, 5.2, 0.4, 0.07)


func _rock_side() -> void:
	_hang()
	await _wait(0.8)
	Input.action_release("move_up")
	Input.action_press("move_right")
	await _wait(0.6)
	await _eight("rock_side", 0.0, 6.0, 1.0, 0.08)


func _rock_down() -> void:
	_hang()
	await _wait(1.6)
	Input.action_release("move_up")
	Input.action_press("move_down")
	await _wait(0.6)
	await _eight("rock_down", -0.8, 5.6, 0.4, 0.08)


func _snow() -> void:
	await _climb_at(Legs.steep(_game.land, 53.0, 64.0, false, 10.0))
	await _wait(1.2)
	await _eight("snow", 0.9, 5.6, 0.4, 0.07)


func _slope() -> void:
	await _climb_at(Legs.steep(_game.land, 40.0, 47.0, false, 12.0))
	await _wait(1.0)
	await _eight("slope", 1.2, 5.2, 0.6, 0.07)


## Up to the edge and over it.
func _top() -> void:
	await _climb_at(Legs.steep(_game.land, 62.0, 86.0, true, 5.0))
	var ascent := _rider.afoot.ascent
	for i in 2400:
		await get_tree().physics_frame
		_game.camera.yaw = _rider.heading
		if ascent.mode == Ascent.Mode.TOP:
			break
	await _eight("top", 1.1, 6.0, 0.8, 0.13)


## The same as the player sees it.
func _top_seen() -> void:
	await _climb_at(Legs.steep(_game.land, 62.0, 86.0, true, 5.0))
	for i in 2400:
		await get_tree().physics_frame
		if _rider.afoot.ascent.mode == Ascent.Mode.TOP:
			break
	await _seen("top_seen", 0.2)


func _rock_seen() -> void:
	_hang()
	await _wait(2.0)
	await _seen("rock_seen", 0.12)


func _seen(what: String, step: float) -> void:
	var view := get_viewport()
	view.disable_3d = false
	for i in 8:
		await _wait(step)
		for k in 2:
			await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var wide := image.get_height() * 3 / 4
		image = image.get_region(
			Rect2i((image.get_width() - wide) / 2, 0, wide, image.get_height())
		)
		image.save_png(_folder.path_join("%s_%d.png" % [what, i]))
	view.disable_3d = true
