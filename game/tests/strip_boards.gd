extends "res://tests/strip.gd"
## Everything to ride down on: how it looks and how a body moves on it.

var _floor: MeshInstance3D
var _way := 0.0


## With FAST=1 only the body and a piece of level floor are drawn, which takes no time at all.
func _eight(what: String, turn := 2.3, far := 4.4, high := 1.3, step := 0.1) -> void:
	if OS.has_environment("FAST"):
		if _floor == null:
			_floor = MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(7.0, 7.0)
			_floor.mesh = plane
			_floor.layers = 2
			add_child(_floor)
			get_tree().process_frame.connect(_lay_floor)
		for part: VisualInstance3D in _game.body.find_children(
			"*", "VisualInstance3D", true, false
		):
			part.layers = 2
		_game.camera.cull_mask = 2
	await super(what, turn, far, high, step)
	_game.camera.cull_mask = 0xFFFFF


func _lay_floor() -> void:
	var at := _rider.visible_position
	var flat := Vector3(at.x, _game.land.floor_at(at + Vector3.UP * 0.5), at.z)
	var up := _game.land.normal_at(at.x, at.z, 1.5)
	_floor.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), flat)


## The models side by side, on the snow in front of the camera.
func _models() -> void:
	_put(Vector2(-60, 780), Vector2(-60, 900))
	await _wait(0.3)
	_game.camera.set_process(false)
	_game.body.visible = false
	var at := _rider.position
	var x := 0.0
	for id: String in Gear.MODELS:
		var node := Kit.put(_game, id, "sky")
		node.position = at + Vector3(x, 1.2, 0.0)
		node.rotation = Vector3(1.0, 0.45, 0.0)
		node.set_meta("place", x)
		x += 0.75
	_game.camera.position = at + Vector3(x * 0.5 - 0.4, 1.3, 4.6)
	_game.camera.look_at(at + Vector3(x * 0.5 - 0.4, 1.1, 0.0))
	get_viewport().disable_3d = false
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder.path_join("models.png"))
	get_viewport().disable_3d = true
	_game.camera.set_process(true)
	_game.body.visible = true


func _with(id: String, run := "Long Ribbon", at := 0.30, speed := 15.0) -> void:
	Journey.settings.gear = id
	_game.apply_settings()
	var spot := _on_run(run, at)
	_put(spot[0], spot[1], speed)


## A hard turn to the right and one to the left, whatever way the camera looks.
func _turns(id: String, turn := 2.3) -> void:
	_with(id)
	for k in 2:
		var way := -1.1 if k == 0 else 1.1
		for i in 45:
			_steer(_rider.forward().rotated(Vector3.UP, way))
			await get_tree().physics_frame
		get_tree().physics_frame.connect(_keep_turning)
		_way = way
		await _eight("%s_turn%d%s" % [id, int(turn * 10), "rl"[k]], turn, 4.8, 1.2, 0.09)
		get_tree().physics_frame.disconnect(_keep_turning)


func _keep_turning() -> void:
	_steer(_rider.forward().rotated(Vector3.UP, _way))


func _steer(way: Vector3) -> void:
	var stick := way.rotated(Vector3.UP, -_rider.view_yaw)
	for pair: Array in [
		["move_right", stick.x],
		["move_left", -stick.x],
		["move_down", stick.z],
		["move_up", -stick.z]
	]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _board() -> void:
	await _turns("snowboard", 0.4)


func _board2() -> void:
	await _turns("snowboard", 2.6)


func _surfer() -> void:
	await _turns("surfer", 2.6)


func _sledge() -> void:
	await _turns("sledge", 2.5)


func _stop_on(id: String) -> void:
	_with(id)
	await _wait(0.6)
	Input.action_press("move_down")
	await _eight(id + "_stop", 2.6, 4.8, 1.2, 0.15)


func _board_stop() -> void:
	await _stop_on("snowboard")


func _sledge_stop() -> void:
	await _stop_on("sledge")


## Walk downhill and get on.
func _on(id: String) -> void:
	_with(id, "Moonlight", 0.4, 0.0)
	await _wait(0.5)
	Input.action_press("move_up")
	await _wait(0.05)
	await _eight(id + "_on", 1.7, 5.2, 1.2, 0.09)


func _board_on() -> void:
	await _on("snowboard")


func _sledge_on() -> void:
	await _on("sledge")


func _walk_with(id: String) -> void:
	Journey.settings.gear = id
	_game.apply_settings()
	_put(Vector2(-40, 800), Vector2(-60, 900))
	Input.action_press("move_up")
	await _wait(1.6)
	await _eight(id + "_walk", 2.0, 5.5, 1.4, 0.09)


func _board_walk() -> void:
	await _walk_with("snowboard")


func _surfer_walk() -> void:
	await _walk_with("surfer")


func _sledge_walk() -> void:
	await _walk_with("sledge")


## Every grab once.
func _grabs(id: String) -> void:
	for i in Gear.of(id).grabs.size():
		_with(id, "Moonlight", 0.4, 14.0)
		_rider.position.y += 12.0
		_rider._leave_ground()
		_rider.tricks._next = i
		await _wait(0.2)
		Input.action_press("trick")
		await _wait(0.45)
		await _eight("%s_grab%d" % [id, i], 2.2, 4.4, 0.6, 0.02)
		_release()


func _board_grabs() -> void:
	await _grabs("snowboard")


func _surfer_grabs() -> void:
	await _grabs("surfer")


func _sledge_grabs() -> void:
	await _grabs("sledge")


func _more() -> void:
	# Pushing along the flat, sitting down, the chair, the wing.
	_with("snowboard", "Sister's Way", 0.98, 3.0)
	_put(Vector2(-60, 780), Vector2(-60, 900), 2.0)
	Input.action_press("move_down")
	_rider.state = Rider.State.SKI
	await _wait(0.8)
	await _eight("more_push", 2.2, 4.8, 1.2, 0.11)
	_release()


func _board_sit() -> void:
	_with("snowboard", "Moonlight", 0.4, 0.0)
	_rider.state = Rider.State.SKI
	await _wait(1.6)
	await _eight("board_sit", 2.6, 4.8, 1.2, 0.30)
	await _eight("board_sit_a", 1.2, 4.0, 1.0, 0.02)
	Input.action_press("move_up")
	await _eight("board_sit_b", 2.6, 4.0, 1.0, 0.08)


func _hanging() -> void:
	for id: String in ["snowboard", "surfer", "sledge"]:
		_with(id)
		_put(Vector2(60, -300), Vector2(140, 100), 15.0, 60.0)
		await _press("jump")
		await _wait(1.0)
		await _eight(id + "_glide", 2.6, 4.8, 0.2, 0.02)


func _on_the_chair() -> void:
	for id: String in ["snowboard", "surfer", "sledge"]:
		_with(id)
		_rider.place(_game.lifts[1].stations[0].on_deck(10.8, 0.0), 0.0)
		_game.hud.ride_wanted.emit(true)
		for i in 200:
			await _wait(0.25)
			if _rider.state == Rider.State.RIDE:
				break
		await _wait(6.0)
		await _eight(id + "_chair", 2.6, 4.8, 0.2, 0.02)


## Half a turn in the air and landing the other way round, then pressing the tail.
func _switch() -> void:
	_with("snowboard", "Moonlight", 0.4, 14.0)
	_rider.position.y += 3.5
	_rider._leave_ground()
	await _wait(0.1)
	_rider.whirl(Vector2(1, 0))
	await _eight("switch", 2.4, 5.0, 1.0, 0.14)
	Input.action_press("trick")
	await _wait(0.4)
	await _eight("switch_press", 1.9, 4.6, 1.0, 0.08)
	Input.action_release("trick")


## Down a steep place on one edge, to and fro.
func _leaf() -> void:
	_with("snowboard", "Moonlight", 0.4, 0.5)
	var form := _game.land.round_at(_rider.position.x, _rider.position.z)
	var across := Vector3(form.z, 0.0, -form.y).normalized()
	for k in 2:
		_way = 0.0
		for i in 50:
			_steer(across * (1.0 if k == 0 else -1.0))
			await get_tree().physics_frame
		await _eight("leaf_%s" % "rl"[k], 2.4, 5.0, 1.2, 0.10)


func _skis() -> void:
	await _turns("skis", 2.7)


func _falling(id: String) -> void:
	_with(id)
	await _wait(0.5)
	_rider._fall_over(_rider.velocity)
	await _eight(id + "_fall", 1.9, 6.0, 1.6, 0.22)


func _board_fall() -> void:
	await _falling("snowboard")


func _sledge_fall() -> void:
	await _falling("sledge")


## What the crowd does on boards and sledges: one picture for each movement, eight moments in a row.
func _others() -> void:
	_put(Vector2(-60, 780), Vector2(-60, 900))
	await _wait(0.3)
	_game.camera.set_process(false)
	_game.body.visible = false
	for other: String in ["Land", "Scenery", "Forest", "Crowd", "Hud"]:
		_game.get_node(other).visible = false
	_game.camera.cull_mask = 2
	var at := _rider.position + Vector3.UP * 60.0
	var floor_plane := MeshInstance3D.new()
	floor_plane.mesh = PlaneMesh.new()
	(floor_plane.mesh as PlaneMesh).size = Vector2(60.0, 30.0)
	floor_plane.layers = 2
	_game.add_child(floor_plane)
	floor_plane.global_position = at
	var k := 0
	for move: String in People.MOVES:
		if not (move.begins_with("board_") or move.begins_with("sledge_")):
			continue
		var made: Array[Node] = []
		var spots: Array[Transform3D] = []
		for i in 8:
			spots.append(Transform3D(Basis(Vector3.UP, 2.4), at + Vector3(i * 1.75, 0.0, 0.0)))
		var people := Kit.many(_game, "sledge", spots)
		people.multimesh = people.multimesh.duplicate()
		people.multimesh.instance_count = 0
		people.multimesh.use_custom_data = true
		people.multimesh.mesh = People.mesh(0)
		people.material_override = People.material(true)
		people.multimesh.instance_count = 8
		for i in 8:
			people.multimesh.set_instance_transform(i, spots[i])
			people.multimesh.set_instance_color(i, Color("e0713c").srgb_to_linear())
			var loops: bool = People.MOVES[move][1] == 0.0
			var t := i / (8.0 if loops else 7.0)
			var row := People.moment(move, t, 3) if loops else People.moment_once(move, t, 3)
			people.multimesh.set_instance_custom_data(i, row)
		made.append(people)
		if move.begins_with("sledge_"):
			made.append(Kit.many(_game, "sledge", spots))
		for node: VisualInstance3D in made:
			node.layers = 2
		_game.camera.position = at + Vector3(6.1, 2.2, 9.0)
		_game.camera.fov = 22.0
		_game.camera.look_at(at + Vector3(6.1, 0.7, 0.0))
		get_viewport().disable_3d = false
		for i in 3:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.save_png(_folder.path_join("others_%d.png" % k))
		get_viewport().disable_3d = true
		for node in made:
			node.queue_free()
		k += 1
	_game.camera.set_process(true)
	_game.body.visible = true
