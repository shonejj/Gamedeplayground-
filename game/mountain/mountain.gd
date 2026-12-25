class_name Mountain
extends Node3D
## The game: puts the rider on the mountain and connects lifts, flags, menus and map.

const START_FLAG := "highdeck"

## So many seconds of trying to move without getting anywhere, and the game offers a way out.
const LOST_AFTER := 7.0

var is_ready := false  # everything has been drawn once
var lifts: Array[Lift] = []

var gear_screen := GearScreen.new()

var _veil := Veil.new()
var _flight := TitleFlight.new()
var _lost := 0.0
var _lost_at := Vector3.ZERO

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
@onready var _music: Music = $Music


func _ready() -> void:
	for plan: Dictionary in Land.places.lifts:
		var lift := Lift.new()
		lift.land = land
		lift.plan = plan
		lift.rider = rider
		add_child(lift)
		lifts.append(lift)
	add_child(_veil)
	add_child(gear_screen)
	if Loading.now == null:
		_veil.cover()
	hud.ride_wanted.connect(_ride)
	menu.rescue_wanted.connect(_rescue)
	map.travel_wanted.connect(travel)
	rider.bumped.connect(func() -> void: forest.shake(rider.position, -rider.forward()))
	menu.started.connect(_start)
	menu.restarted.connect(_restart)
	menu.map_wanted.connect(_open_map)
	gear_screen.picked.connect(apply_settings)
	menu.settings_changed.connect(apply_settings)
	map.closed.connect(func() -> void: get_tree().paused = false)
	for layer: Node in [menu, map, gear_screen]:
		layer.connect("visibility_changed", _show_touch)
	Input.joy_connection_changed.connect(_on_pad_changed)
	Page.on_left(_take_a_break)
	flags.raised.connect(func(_id: String, _place: String) -> void: menu.settings_changed.emit())
	var first := Journey.last_flag if Journey.last_flag != "" else START_FLAG
	put_at_flag(first)
	var before := Page.place_before_trouble()
	if before != Vector3.INF:
		rider.place(before, rider.heading)
		camera.snap()
		land.refresh(camera.position)
	apply_settings()
	rider.set_physics_process(false)
	hud.visible = false
	touch.visible = false
	camera.closeness = 0.0
	_flight.land = land
	add_child(_flight)
	var eye: Camera3D = camera
	if before == Vector3.INF:
		_flight.begin(first, camera)
		land.refresh(_flight.position)
		menu.show_title()
		eye = _flight
	_music.begin()
	# Drawing for the first time takes long. Do it behind the loading picture.
	var everything := WarmUp.of(self, eye)
	var done := 0.0
	while done < 1.0:
		done = everything.show_more()
		await _picture()
		Loading.tell(done * WarmUp.ready_part())
	Page.mark("brought out")
	await WarmUp.all_ready()
	Page.mark("surfaces ready")
	if not OS.has_feature("web"):
		# Once without shadows, for the day a slow device has to leave them out.
		_quality.weather.set_shadows(0.0)
		await _picture()
		_quality.apply()
	everything.finish()
	for i in 3:
		await _picture()
	await WarmUp.all_ready()
	await Pictures.first_ones()
	is_ready = true
	_veil.lift()
	Loading.finish()
	Page.mark("ready")
	print("GAME_READY")
	if before != Vector3.INF:
		camera.closeness = 1.0
		menu.go()  # straight on after trouble, without the title
	await WarmUp.prepare(self, _quality.has_shadows(), _quality.weather.environment)
	Page.mark("everything ready")
	_quality.set_process(true)


func _picture() -> void:
	var has_screen := DisplayServer.get_name() != "headless"
	await (RenderingServer.frame_post_draw if has_screen else get_tree().process_frame)


func _enter_tree() -> void:
	Page.attach(get_tree())
	Journey.load_save()


func put_at_flag(id: String) -> void:
	for flag: Dictionary in Land.places.flags:
		if flag.id == id:
			var at := Land.vec(flag.p)
			var beside := at + Vector3(2.0, 0.0, 2.0)
			var way := _way_down(at)
			rider.place(beside, atan2(-way.x, -way.z))
	camera.snap()
	land.refresh(camera.position)


## Towards the closest run, so it is the first thing to see; without one, down the slope.
func _way_down(at: Vector3) -> Vector3:
	const REACH := 45.0
	const AHEAD := 9  # points further along the run, about 100 m
	var best := REACH
	var way := land.normal_at(at.x, at.z, 14.0)
	for run: Array in Land.places.runs.values():
		for i in range(0, run.size() - AHEAD, 2):
			var away := Vector2(run[i][0] - at.x, run[i][2] - at.z).length()
			if away < best:
				best = away
				way = Land.vec(run[i + AHEAD]) - at
	return way


func apply_settings() -> void:
	var settings := Journey.settings
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Effects"), not settings.sound)
	_music.set_on(settings.music)
	_quality.apply()
	body.set_wing(["wing", "wing_b", "wing_c"][int(settings.wing)])
	rider.is_goofy = settings.goofy
	rider.take(Gear.of(settings.gear))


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
	if rider.is_physics_processing():
		Page.tell_place(rider.position)


func _show_touch() -> void:
	var is_busy := menu.visible or map.visible or gear_screen.visible
	touch.visible = Keys.device == Keys.Device.TOUCH and not is_busy


func _physics_process(delta: float) -> void:
	if not rider.is_physics_processing():
		return
	_notice_lost(delta)
	if gear_screen.is_at_rack(rider):
		# Right in front of a ski rack the rack counts, not the lift behind it.
		hud.offer("gear", "Take another", gear_screen.open, 3)
		return
	if _lost > LOST_AFTER:
		hud.offer("rescue", "Back to the last flag", _rescue, -1)
	var lift := lift_here()
	if lift:
		var stop := lift.station_near(rider.position)
		if lift.goes_up_from(stop):
			hud.offer("ride_up", "Ride up", hud.ride_wanted.emit.bind(true), 2)
		if stop > 0:
			hud.offer("ride_down", "Ride down", hud.ride_wanted.emit.bind(false), 1)


## Counts how long somebody has been trying to leave a place.
func _notice_lost(delta: float) -> void:
	var at := rider.position
	if at.distance_to(_lost_at) > 7.0 or rider.state == Rider.State.RIDE:
		_lost_at = at
		_lost = 0.0
	elif Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.3:
		_lost += delta


## Brings the rider back to the last flag.
func _rescue() -> void:
	travel(Journey.last_flag if Journey.last_flag != "" else START_FLAG)


## Brings the rider to a flag.
func travel(id: String) -> void:
	Sfx.play("tap")
	await _veil.behind(
		func() -> void:
			if rider.lift:
				rider.lift.release()
			put_at_flag(id)
			_lost = 0.0
	)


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
		lift.ask(rider, up)


func _start() -> void:
	rider.set_physics_process(true)
	hud.visible = true
	_flight.lead_to(camera)


func _restart() -> void:
	flags.reset()
	if rider.lift:
		rider.lift.release()
	put_at_flag(START_FLAG)
	_start()


func _open_map() -> void:
	get_tree().paused = true
	map.open()


## The player looks somewhere else, or the pad fell asleep: the game waits.
func _take_a_break() -> void:
	if is_ready and rider.is_physics_processing() and not get_tree().paused:
		menu.open()


func _on_pad_changed(pad: int, is_there: bool) -> void:
	if not is_there and Keys.device == Keys.Device.PAD and Keys.pad == pad:
		_take_a_break()


func _notification(what: int) -> void:
	# Phones may close the game at any time once it is in the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		Journey.save()
	# In tests other windows come and go, so only when it runs by itself.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if is_node_ready() and get_tree().current_scene == self:
			_take_a_break()
