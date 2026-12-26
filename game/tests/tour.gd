extends Node
## Plays short scenes of the real game and takes a picture of each:
##   tests/tour.tscn -- <folder> [scene...]
## Add @ and a distance to a scene to see the rider from close by, as in ski@6.

const PARTICLE_FRAMES := 36

var _game: Mountain
var _rider: Rider
var _folder := ""
var _near := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	Journey.save_path = "user://tour.json"
	DirAccess.remove_absolute(Journey.save_path)
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_rider = _game.rider
	seed(5)
	get_viewport().disable_3d = true
	while not _game.is_ready:
		await get_tree().process_frame
	_game.get_node("Quality").set_process(false)
	_game._veil.visible = false
	if OS.has_environment("MOOD"):
		(_game.get_node("Weather") as Weather).set_mood(OS.get_environment("MOOD"))
	var scenes := args.slice(1)
	if scenes.is_empty():
		scenes = [
			"title",
			"deck",
			"ski",
			"jump",
			"glide",
			"gondola",
			"chair",
			"climb",
			"village",
			"lake",
			"skate",
			"pirouette",
			"hockey",
			"gorge",
			"map",
			"pause"
		]
	for scene in scenes:
		var since := Time.get_ticks_msec()
		if scene != "title":
			_quick_start()
		_near = scene.get_slice("@", 1).to_float() if "@" in scene else 0.0
		await call("_" + scene.get_slice("@", 0))
		print(
			(
				"%s: %d draws, %dk triangles, %s at %s"
				% [
					scene,
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
					Rider.State.keys()[_rider.state],
					Vector3i(_rider.position),
				]
			)
		)
		print("  %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
		_release()
	get_tree().quit()


func _quick_start() -> void:
	if _game.menu.on_title:
		_game.menu._on_go()
	for hint: String in ["walk", "look", "ski", "tuck", "trick", "jump", "wing", "fold", "ride"]:
		Journey.learned[hint] = true
	_game.camera.closeness = 1.0


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _press(action: String, seconds := 0.05) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)


func _release() -> void:
	for action: String in [
		"move_up", "move_down", "move_left", "move_right", "jump", "trick", "tuck", "interact"
	]:
		Input.action_release(action)


## Nothing is drawn while a scene plays, only the last moments before the picture.
func _snap(shot: String) -> void:
	var view := get_viewport()
	view.disable_3d = false
	# Particles only move while pictures are drawn. Pictures of nothing else are quick.
	var weather: Weather = _game.get_node("Weather")
	for snow: Node in _game.find_children("*", "GPUParticles3D", true, false):
		snow.layers = 3
	var sharpness := view.scaling_3d_scale
	weather.set_shadows(0.0)
	_game.camera.cull_mask = 2
	view.scaling_3d_scale = 0.25
	for i in PARTICLE_FRAMES:
		await RenderingServer.frame_post_draw
	get_tree().paused = true
	_game.get_node("Quality").apply()
	_game.camera.cull_mask = 0xFFFFF
	view.scaling_3d_scale = sharpness
	if _near > 0.0:
		var middle := _rider.visible_position + Vector3.UP * 1.1
		var from := Basis(Vector3.UP, _rider.heading + 2.5) * Vector3(0.0, 0.32, -1.0)
		_game.camera.set_process(false)
		_game.camera.position = middle + from * _near
		var at := _game.camera.position
		_game.camera.position.y = maxf(at.y, _game.land.height_at(at.x, at.z) + 1.5)
		_game.camera.look_at(middle)
	for i in 3:
		await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(
		_folder.path_join(shot + ("_near" if _near > 0.0 else "") + ".png")
	)
	view.disable_3d = true
	get_tree().paused = false
	_game.camera.set_process(true)


func _put(at: Vector2, toward: Vector2, speed := 0.0, height := 0.0) -> void:
	var way := (toward - at).normalized()
	_rider.place(Vector3(at.x, _game.land.height_at(at.x, at.y), at.y), atan2(-way.x, -way.y))
	if speed > 0.0:
		_rider.state = Rider.State.SKI if height == 0.0 else Rider.State.AIR
		_rider.velocity = Vector3(way.x, 0.0, way.y) * speed
		_rider.position.y += height
		_rider.cut()
	_rider._physics_process(1.0 / 60.0)
	_rider._process(0.0)
	_game.camera.snap()
	_game.land.refresh(_game.camera.position)


## A place on the map: so many metres east and south of the middle of a building place.
func _spot(pad: String, east: float, south: float) -> Vector2:
	var at := Land.beside(pad, east, south)
	return Vector2(at.x, at.z)


## A point on a run, and the next one along it.
func _on_run(run: String, at: float) -> Array[Vector2]:
	var line: Array = Land.places.runs[run]
	var i := int(at * (line.size() - 3))
	return [Vector2(line[i][0], line[i][2]), Vector2(line[i + 2][0], line[i + 2][2])]


func _title() -> void:
	await _wait(1.0)
	await _snap("title")


func _deck() -> void:
	_game.put_at_flag("highdeck")
	await _wait(1.0)
	await _snap("deck")


func _ski() -> void:
	var spot := _on_run("Long Ribbon", 0.30)
	_put(spot[0], spot[1], 15.0)
	Input.action_press("move_up")
	await _wait(2.4)
	Input.action_press("trick")
	Input.action_press("move_right")
	await _wait(0.9)
	await _snap("ski")


func _jump() -> void:
	var spot := _on_run("Moonlight", 0.35)
	_put(spot[0], spot[1], 20.0)
	Input.action_press("move_up")
	await _wait(1.0)
	await _press("jump")
	Input.action_release("move_up")
	Input.action_press("trick")
	await _wait(0.45)
	await _snap("jump")


func _glide() -> void:
	_put(_spot("highdeck", 60.0, 35.0), _spot("midway", 220.0, -10.0), 15.0, 60.0)
	await _press("jump")
	await _wait(0.5)
	Input.action_press("move_up")
	await _wait(2.6)
	Input.action_press("move_right")
	await _wait(0.8)
	await _snap("glide")


func _start_skating(x: float, z: float, way: Vector2, speed: float) -> void:
	var rink := _game.land.ovals[0].middle
	var at := Vector2(rink.x + x, rink.z + z)
	_put(at, at + way)
	_rider._start_skating()
	_rider.velocity = _rider.forward() * speed


func _rink() -> void:
	_start_skating(38.0, 0.0, Vector2(-1, 0), 0.0)
	await _wait(1.0)
	await _snap("rink")


func _skate() -> void:
	_start_skating(24.0, 4.0, Vector2(-1, 0), 6.0)
	Input.action_press("move_up")
	await _wait(1.9)
	Input.action_press("move_right")
	await _wait(0.5)
	await _snap("skate")


func _stride() -> void:
	_start_skating(24.0, 4.0, Vector2(-1, 0), 6.0)
	Input.action_press("move_up")
	await _wait(2.05)
	await _snap("stride")


func _pirouette() -> void:
	_start_skating(8.0, 3.0, Vector2(-1, 0), 6.0)
	Input.action_press("trick")
	await _wait(1.7)
	await _snap("pirouette")


func _stop() -> void:
	_start_skating(14.0, 3.0, Vector2(-1, 0), 11.0)
	await _wait(0.5)
	Input.action_press("move_down")
	await _wait(0.4)
	await _snap("stop")


func _leap() -> void:
	_start_skating(14.0, 3.0, Vector2(-1, 0), 9.0)
	Input.action_press("move_up")
	await _wait(0.4)
	await _press("jump")
	Input.action_press("trick")
	Input.action_press("move_right")
	await _wait(0.3)
	await _snap("leap")


func _hockey() -> void:
	_start_skating(0.0, 47.0, Vector2(1, 0.6), 7.0)
	Input.action_press("move_up")
	await _wait(1.4)
	await _snap("hockey")


func _gondola() -> void:
	_put(_spot("base", 20.0, 2.0), _spot("base", 0.0, -115.0))
	_rider.place(_game.lifts[0].stations[0].on_deck(11.0, 0.0), 0.0)
	await _wait(0.5)
	await _snap("station")
	_game.hud.ride_wanted.emit(true)
	Input.action_press("tuck")
	for i in 100:
		await _wait(0.5)
		if _rider.position.y > 500.0:
			break
	await _snap("gondola")


func _chair() -> void:
	_rider.place(_game.lifts[1].stations[0].on_deck(10.8, 0.0), 0.0)
	_game.camera.snap()
	_game.hud.ride_wanted.emit(true)
	for i in 60:
		await _wait(0.5)
		if _rider.position.y > 500.0:
			break
	await _snap("chair")


func _walk() -> void:
	_put(_spot("village", 20.0, 0.0), _spot("village", 0.0, 100.0))
	Input.action_press("move_up")
	await _wait(1.3)
	await _snap("walk")


func _stand() -> void:
	_put(_spot("village", 0.0, -20.0), _spot("village", 0.0, 100.0))
	await _wait(1.0)
	await _snap("stand")


func _tuck() -> void:
	var spot := _on_run("Long Ribbon", 0.30)
	_put(spot[0], spot[1], 15.0)
	Input.action_press("move_up")
	Input.action_press("tuck")
	await _wait(1.5)
	await _snap("tuck")


## Hard turns in deep snow beside the run.
func _drift() -> void:
	var spot := _on_run("Moonlight", 0.55)
	_put(spot[0] - Vector2(28, 0), spot[1] - Vector2(28, 0), 17.0)
	Input.action_press("move_up")
	await _wait(1.3)
	Input.action_press("move_right")
	await _wait(0.75)
	await _snap("drift")


func _cruise() -> void:
	var spot := _on_run("Long Ribbon", 0.30)
	_put(spot[0], spot[1], 15.0)
	Input.action_press("move_up")
	await _wait(1.5)
	Input.action_press("move_left")
	await _wait(0.35)
	await _snap("cruise")


func _fall() -> void:
	var spot := _on_run("Long Ribbon", 0.30)
	_put(spot[0], spot[1], 15.0)
	await _wait(0.5)
	_rider._fall_over(_rider.velocity)
	await _wait(0.55)
	await _snap("fall")


func _climb() -> void:
	_put(_spot("highdeck", -60.0, -85.0), _spot("crown", 0.0, 0.0))
	Input.action_press("move_up")
	await _wait(3.0)
	await _snap("climb")


## The same view at the highest and the lowest quality.
func _low() -> void:
	var quality: Quality = _game.get_node("Quality")
	for level: int in [3, 0]:
		quality.level = level
		quality.apply()
		_put(_spot("highdeck", -60.0, 105.0), _spot("midway", 20.0, -110.0))
		await _wait(0.3)
		await _snap("quality_%d" % level)


func _village() -> void:
	_put(_spot("village", 0.0, -20.0), _spot("village", 0.0, 100.0))
	Input.action_press("move_up")
	await _wait(1.5)
	await _snap("village")


func _lake() -> void:
	_put(_spot("lakeside", -20.0, 0.0), _spot("lakeside", -170.0, 80.0), 9.0)
	Input.action_press("move_up")
	await _wait(2.0)
	await _snap("lake")


func _gorge() -> void:
	var bridge: Dictionary = Land.places.bridges[1]
	_put(Vector2(bridge.a[0], bridge.a[2]), Vector2(bridge.b[0], bridge.b[2]))
	Input.action_press("move_up")
	await _wait(6.0)
	await _snap("gorge")


func _map() -> void:
	Journey.flags = {"highdeck": true, "midway": true, "lake": true}
	_game._open_map()
	await get_tree().create_timer(0.4).timeout
	await _snap("map")
	_game.map.close()


func _pause() -> void:
	if OS.has_environment("TOUCH"):
		Keys.device = Keys.Device.TOUCH
	_game.menu.open()
	await get_tree().create_timer(0.4).timeout
	await _snap("pause")
	_game.menu.close()
