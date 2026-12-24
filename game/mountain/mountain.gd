class_name Mountain
extends Node3D
## The game: puts the rider on the mountain and connects lifts, flags, menus and map.

const START_FLAG := "highdeck"

var lifts: Array[Lift] = []

@onready var land: Land = $Land
@onready var forest: Forest = $Forest
@onready var rider: Rider = $Rider
@onready var body: RiderBody = $Body
@onready var camera: RiderCamera = $Camera
@onready var flags: Flags = $Flags
@onready var hud: Hud = $Hud
@onready var menu: Menu = $Menu
@onready var map: MapView = $MapLayer/Map
@onready var touch: TouchControls = $Touch/Controls
@onready var _marker: Control = $Hud/Root/Marker
@onready var _quality: Quality = $Quality
@onready var _music: AudioStreamPlayer = $Music


func _ready() -> void:
	for plan: Dictionary in Land.places.lifts:
		var lift := Lift.new()
		lift.land = land
		lift.plan = plan
		add_child(lift)
		lifts.append(lift)
	hud.ride_wanted.connect(_ride)
	rider.bumped.connect(func() -> void: forest.shake(rider.position, -rider.forward()))
	menu.started.connect(_start)
	menu.restarted.connect(_restart)
	menu.map_wanted.connect(_open_map)
	menu.settings_changed.connect(apply_settings)
	map.closed.connect(func() -> void: get_tree().paused = false)
	flags.raised.connect(func(_id: String, _place: String) -> void: menu.settings_changed.emit())
	put_at_flag(Journey.last_flag if Journey.last_flag != "" else START_FLAG)
	apply_settings()
	rider.set_physics_process(false)
	camera.closeness = 0.0
	camera.from_title = true
	hud.visible = false
	touch.visible = false
	menu.show_title()
	_music.play()
	# Drawing for the first time takes long. Do it behind the loading picture.
	var has_screen := DisplayServer.get_name() != "headless"
	var everything := WarmUp.of(self, camera)
	for i in 4:
		# Once without shadows, for the day a slow device has to leave them out.
		_quality.weather.set_shadows(0.0 if i == 1 else 1.0)
		await (RenderingServer.frame_post_draw if has_screen else get_tree().process_frame)
	everything.queue_free()
	_quality.apply()
	Page.show_game()
	print("GAME_READY")


func _enter_tree() -> void:
	Page.attach(get_tree())
	Journey.load_save()


func put_at_flag(id: String) -> void:
	for flag: Dictionary in Land.places.flags:
		if flag.id == id:
			var at := Land.vec(flag.p)
			var beside := at + Vector3(2.0, 0.0, 2.0)
			var ground := land.normal_at(at.x, at.z, 14.0)
			rider.place(beside, atan2(-ground.x, -ground.z))
	camera.snap()
	land.refresh(camera.position)


func apply_settings() -> void:
	var settings := Journey.settings
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Effects"), not settings.sound)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), not settings.music)
	_quality.apply()
	body.set_wing(["wing", "wing_b", "wing_c"][int(settings.wing)])


func _input(event: InputEvent) -> void:
	Keys.notice(event)
	if event is InputEventScreenTouch:
		_show_touch()  # at once: this very finger wants to do something


func _unhandled_input(event: InputEvent) -> void:
	if menu.on_title or map.visible:
		return
	if event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		_open_map()


func _process(_delta: float) -> void:
	# What stands between the player and the camera turns see-through, but not in the title view.
	var seen := rider.visible_position + Vector3.UP * (1.4 if camera.closeness > 0.6 else -9999.0)
	Kit.set_focus(seen)
	forest.set_focus(seen)
	_show_touch()
	_marker.visible = rider.is_physics_processing()


func _show_touch() -> void:
	touch.visible = Keys.device == Keys.Device.TOUCH and not menu.visible and not map.visible


func _physics_process(_delta: float) -> void:
	if not rider.is_physics_processing():
		return
	var lift := lift_here()
	if lift == null:
		hud.offer_ride(false, false)
		return
	var stop := lift.station_near(rider.position)
	var up := lift.goes_up_from(stop)
	var down := stop > 0
	hud.offer_ride(up, down)
	if Input.is_action_just_pressed("interact"):
		_ride(up)
	elif Input.is_action_just_pressed("trick") and up and down:
		_ride(false)


## The lift whose station is close by. On skis too: nobody has to find the stairs.
func lift_here() -> Lift:
	if rider.on_snow() and rider.speed() < 13.0:
		for lift in lifts:
			if lift.station_near(rider.position) >= 0:
				return lift
	return null


func _ride(up: bool) -> void:
	var lift := lift_here()
	if lift:
		Sfx.play("tap")
		lift.ask(rider, up)


func _start() -> void:
	rider.set_physics_process(true)
	hud.visible = true
	camera.fly_in()


func _restart() -> void:
	flags.reset()
	if rider.lift:
		rider.lift.release()
	put_at_flag(START_FLAG)
	_start()


func _open_map() -> void:
	get_tree().paused = true
	map.open()


func _notification(what: int) -> void:
	# Phones may close the game at any time once it is in the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		Journey.save()
