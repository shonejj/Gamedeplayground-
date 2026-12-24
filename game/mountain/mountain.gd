class_name Mountain
extends Node3D
## The game: puts the rider on the mountain and connects lifts, flags, menus and map.

const START_FLAG := "highdeck"

var lifts: Array[Lift] = []

@onready var land: Land = $Land
@onready var rider: Rider = $Rider
@onready var body: RiderBody = $Body
@onready var camera: RiderCamera = $Camera
@onready var flags: Flags = $Flags
@onready var hud: Hud = $Hud
@onready var menu: Menu = $Menu
@onready var map: MapView = $MapLayer/Map
@onready var touch: Control = $Touch/Controls
@onready var _marker: Control = $Hud/Root/Marker
@onready var _blur: ColorRect = $SoftEdges/Blur
@onready var _music: AudioStreamPlayer = $Music


func _ready() -> void:
	var is_small := (
		OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	)
	get_viewport().msaa_3d = Viewport.MSAA_2X if is_small else Viewport.MSAA_4X
	for plan: Dictionary in Land.places.lifts:
		var lift := Lift.new()
		lift.land = land
		lift.plan = plan
		add_child(lift)
		lifts.append(lift)
	hud.ride_wanted.connect(_ride)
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
	hud.visible = false
	touch.visible = false
	menu.show_title()
	_music.play()


func _enter_tree() -> void:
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
	(_blur.material as ShaderMaterial).set_shader_parameter(
		"strength", 1.0 if settings.blur else 0.0
	)
	body.set_wing(["wing", "wing_b", "wing_c"][int(settings.wing)])


func _input(event: InputEvent) -> void:
	Keys.notice(event)


func _unhandled_input(event: InputEvent) -> void:
	if menu.on_title or map.visible:
		return
	if event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		_open_map()


func _process(_delta: float) -> void:
	Kit.set_focus(rider.visible_position + Vector3.UP * 1.4)
	touch.visible = Keys.device == Keys.Device.TOUCH and not menu.visible and not map.visible
	_marker.visible = rider.is_physics_processing()


func _physics_process(_delta: float) -> void:
	if not rider.is_physics_processing():
		return
	var lift := lift_here()
	if lift == null:
		hud.offer_ride(false, false)
		return
	var stop := lift.stop_at(rider.position)
	var up := lift.goes_up_from(stop)
	var down := stop > 0
	hud.offer_ride(up, down)
	if Input.is_action_just_pressed("interact"):
		_ride(up)
	elif Input.is_action_just_pressed("trick") and up and down:
		_ride(false)


## The lift whose station the rider is standing in.
func lift_here() -> Lift:
	if rider.state == Rider.State.WALK:
		for lift in lifts:
			if lift.stop_at(rider.position) >= 0:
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
	create_tween().tween_property(camera, "closeness", 1.0, 2.6).set_trans(Tween.TRANS_SINE)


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
