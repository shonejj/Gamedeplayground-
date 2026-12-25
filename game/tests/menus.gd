extends Playing
## Takes pictures of title, menus and buttons in windows of several shapes, to look at them:
##   xvfb-run -a -s "-screen 0 2560x1600x24" .tools/godot --path game \
##     --rendering-method gl_compatibility res://tests/menus.tscn -- folder [size] [state...]

const SIZES := {
	"wide": Vector2i(1280, 720),
	"ultra": Vector2i(1720, 720),
	"phone": Vector2i(844, 390),
	"upright": Vector2i(390, 844),
	"tablet": Vector2i(1024, 768),
	"small": Vector2i(360, 640),
}
const STATES: Array[String] = ["title", "pause", "settings", "controls", "gear", "sure", "play"]

var _folder := ""


func _ready() -> void:
	var asked := OS.get_cmdline_user_args()
	_folder = asked[0]
	Journey.save_path = "user://menus.json"
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	while not _game.is_ready:
		await get_tree().process_frame
	(_game.get_node("Quality") as Node).set_process(false)
	for size_name: String in SIZES:
		if asked.size() > 1 and asked[1] != "all" and asked[1] != size_name:
			continue
		get_window().size = SIZES[size_name]
		var is_touch := size_name in ["phone", "small", "tablet"]
		Page.is_handheld = is_touch
		Page.fit(get_window())
		Keys.device = Keys.Device.TOUCH if is_touch else Keys.Device.KEYBOARD
		for i in 4:
			await get_tree().process_frame
		for state in STATES:
			if asked.size() > 2 and state not in asked.slice(2):
				continue
			await _go_to(state)
			await RenderingServer.frame_post_draw
			var picture := get_viewport().get_texture().get_image()
			picture.save_png("%s/%s_%s.png" % [_folder, size_name, state])
	get_tree().quit()


func _go_to(state: String) -> void:
	var menu := _game.menu
	menu._sheet.visible = false
	menu._front.visible = true
	Journey.flags = {} if state == "title" else {"highdeck": true, "midway": true, "lake": true}
	if state == "title":
		menu.show_title()
	elif state != "play":
		menu.on_title = false
		menu.open()
	match state:
		"settings":
			menu._open_settings()
		"controls":
			menu._open("Controls", ControlsPage.new())
		"gear":
			menu._open_gear()
		"sure":
			menu._on_again()
		"play":
			menu.close()
			Journey.learned.clear()
			if not _game.rider.is_physics_processing():
				_game._start()
			_game.camera.closeness = 1.0
	for i in 40 if state == "play" else 12:
		await get_tree().process_frame
