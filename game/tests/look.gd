extends Node
## Takes still pictures from fixed places, without playing, to judge how the mountain looks:
##   tests/look.tscn -- <folder> [view...]
## PARTS=1 also says how many triangles and draws each part of the game takes. LEVEL=0..3 sets the
## quality. NEAR=300 builds all trees up to there from branches, NEAR=0 shows only pictures of them.
## MOOD=dusk sets the weather, see land/mood.gd. MOVIE=40 takes so many pictures while the camera
## moves slowly.

## name: x, z and height above the ground of the camera, then of the point it looks at.
const VIEWS := {
	"ridge": [60, -1000, 90, -240, -420, 0],
	"cliffs": [-180, -840, 60, 180, -500, -10],
	"gorge": [520, -780, 90, 450, -480, 20],
	"run": [-410, -500, 24, -600, -320, 0],
	"lake": [-760, 640, 150, -1100, 960, 0],
	"base": [-265, 1283, 26, -340, 1227, 2],
	"deck": [36, -625, 22, 0, -670, 3],
	"woods": [-1490, 140, 45, -1600, 280, 0],
	"far": [-300, -1360, 60, 400, 1200, 0],
	"village": [-160, 1495, 45, -240, 1405, 0],
}

var _game: Mountain


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Journey.save_path = "user://look.json"
	DirAccess.remove_absolute(Journey.save_path)
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_game.get_node("Quality").set_process(false)
	var quality: Quality = _game.get_node("Quality")
	quality.level = int(OS.get_environment("LEVEL"))
	quality.apply()
	quality.blur.visible = false
	_game.camera.set_process(false)
	_game.menu.visible = false
	_game.get_node("MapLayer").visible = false
	get_viewport().disable_3d = true
	while not _game.is_ready:
		await get_tree().process_frame
	quality.set_process(false)
	_game._veil.visible = false
	_game._flight.set_process(false)
	_game.camera.make_current()
	if OS.has_environment("MOOD"):
		(_game.get_node("Weather") as Weather).set_mood(OS.get_environment("MOOD"))
	if OS.has_environment("NEAR"):
		var near := float(OS.get_environment("NEAR"))
		_game.forest.set_ranges(near, near * 0.5)
	var names := args.slice(1)
	if names.is_empty():
		names = PackedStringArray(VIEWS.keys())
	for id in names:
		# A name from the list, or six numbers: -90,20,30,0,0,0
		var view: Array = VIEWS[id] if id in VIEWS else Array(id.split_floats(","))
		if view.size() < 6:
			print("No place '%s'. There are: %s" % [id, ", ".join(VIEWS.keys())])
			continue
		_game.camera.position = _spot(view[0], view[1], view[2])
		_game.camera.look_at(_spot(view[3], view[4], view[5]))
		_game.camera.fov = 58.0
		_game.land.refresh(_game.camera.position)
		get_viewport().disable_3d = false
		if OS.has_environment("MOVIE"):
			await _film(args[0].path_join(id), _spot(view[3], view[4], view[5]))
			continue
		var since := Time.get_ticks_msec()
		for i in 4:
			await RenderingServer.frame_post_draw
		var each := (Time.get_ticks_msec() - since) / 5
		get_viewport().get_texture().get_image().save_png(args[0].path_join(id + ".png"))
		if OS.has_environment("PARTS"):
			await _count_parts()
		get_viewport().disable_3d = true
		print(
			(
				"%s: %d draws, %dk triangles, %d ms"
				% [
					id,
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
					each,
				]
			)
		)
	get_tree().quit()


## Slowly around what it looks at, and a little closer with every picture.
func _film(to: String, middle: Vector3) -> void:
	for i in int(OS.get_environment("MOVIE")) + 4:
		await RenderingServer.frame_post_draw
		if i >= 4:
			get_viewport().get_texture().get_image().save_png("%s_%03d.png" % [to, i - 4])
		var out := (_game.camera.position - middle) * 0.997
		_game.camera.position = middle + out.rotated(Vector3.UP, deg_to_rad(1.5))
		_game.camera.look_at(middle)


func _count_parts() -> void:
	var whole := _drawn()
	var line := "   "
	for part in _game.get_children():
		if part is Node3D and (part as Node3D).visible:
			(part as Node3D).visible = false
			await RenderingServer.frame_post_draw
			var less := whole - _drawn()
			(part as Node3D).visible = true
			if less.y > 1:
				line += "%s %dk/%d  " % [part.name, less.y, less.x]
	var sun: DirectionalLight3D = _game.get_node("Weather")._sun
	if sun.shadow_enabled:
		sun.shadow_enabled = false
		await RenderingServer.frame_post_draw
		var less := whole - _drawn()
		sun.shadow_enabled = true
		line += "of these for shadows %dk/%d" % [less.y, less.x]
	print(line)
	await RenderingServer.frame_post_draw


## Draw calls and thousands of triangles of the last picture.
func _drawn() -> Vector2i:
	return Vector2i(
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000)
	)


func _spot(x: float, z: float, above: float) -> Vector3:
	return Vector3(x, _game.land.height_at(x, z) + above, z)
