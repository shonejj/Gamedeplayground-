class_name Playing
extends Node
## Plays Powderwing with simulated button presses and fingers. The tests in the other files build on
## this. Names after "--" choose which of them to run.

const FPS := 60
const MOVES: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var _failed := 0
var _checks := 0
var _game: Mountain
var _rider: Rider
var _land: Land


func _ready() -> void:
	seed(1)
	var wanted := OS.get_cmdline_user_args()
	Journey.save_path = "user://test_journey_%d.json" % OS.get_process_id()
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_rider = _game.rider
	_land = _game.land
	_check(_game.menu.visible and not _rider.is_physics_processing(), "opens on the title screen")
	_game.menu._on_go()
	for i in 2:
		await get_tree().process_frame  # nothing has its place before the first picture
	for method: Dictionary in get_method_list():
		var test: String = method["name"]
		if not test.begins_with("test_"):
			continue
		if (
			wanted.is_empty()
			or Array(wanted).any(func(part: String) -> bool: return part != "" and part in test)
		):
			_reset()
			await call(test)
	DirAccess.remove_absolute(Journey.save_path)
	_check(_checks > 1, "at least one test ran")
	print("PLAY_TEST %s: %d checks, %d failed" % ["FAIL" if _failed else "OK", _checks, _failed])
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAILED: ", what)


func _reset() -> void:
	_let_go()
	get_tree().paused = false
	if _rider.lift:
		_rider.lift.release()
	Journey.start_over()
	_game.put_at_flag("highdeck")


func _let_go() -> void:
	for action: String in MOVES + ["jump", "trick", "tuck", "interact", "map"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * FPS)):
		await get_tree().physics_frame


func _tap(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.05)
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	await _wait(0.03)


## A place on the map: so many metres east and south of the middle of a building place.
func _spot(pad: String, east: float, south: float) -> Vector2:
	var at := Land.beside(pad, east, south)
	return Vector2(at.x, at.z)


func _point(p: Array) -> Vector2:
	return Vector2(p[0], p[2])


func _flat() -> Vector2:
	return Vector2(_rider.position.x, _rider.position.z)


## Push the stick towards a place on the map, whatever way the camera looks.
func _steer_to(goal: Vector2) -> void:
	var way := (goal - _flat()).normalized()
	var stick := Vector3(way.x, 0.0, way.y).rotated(Vector3.UP, -_rider.view_yaw)
	if _rider.state == Rider.State.GLIDE:
		# A wing is flown: left and right lean it, whatever way the camera looks.
		var off := wrapf(atan2(-way.x, -way.y) - _rider.heading, -PI, PI)
		stick = Vector3(clampf(-off * 1.5, -1.0, 1.0), 0.0, 0.0)
	var amounts: Array[float] = [-stick.x, stick.x, -stick.z, stick.z]
	for i in 4:
		if amounts[i] > 0.0:
			Input.action_press(MOVES[i], amounts[i])
		else:
			Input.action_release(MOVES[i])


func _put(at: Vector2, toward: Vector2, speed := 0.0, above := 0.0) -> void:
	_let_go()
	var way := (toward - at).normalized()
	_rider.place(Vector3(at.x, _land.height_at(at.x, at.y), at.y), atan2(-way.x, -way.y))
	if speed > 0.0:
		_rider.velocity = Vector3(way.x, 0.0, way.y) * speed
		_rider.state = Rider.State.SKI
	if above > 0.0:
		_rider.position.y += above
		_rider._leave_ground()
	_game.camera.snap()


func _put_at_flag(flag: Dictionary) -> void:
	var at := Land.vec(flag.p)
	_put(Vector2(at.x + 3.0, at.z + 3.0), Vector2(at.x, at.z))
	if at.y > _rider.position.y + 5.0:  # it stands on something that people or ice have built
		_rider.place(at + Vector3(3.0, 0.0, 3.0), _rider.heading)
		_game.camera.snap()


func _on_run(title: String, at: float) -> Array[Vector2]:
	var line: Array = Land.places.runs[title]
	var i := int(at * (line.size() - 3))
	return [Vector2(line[i][0], line[i][2]), Vector2(line[i + 2][0], line[i + 2][2])]


func _ride(lift: Lift, stop: int, up: bool) -> void:
	_let_go()
	_rider.place(lift.stations[stop].on_deck(10.8, 0.0), 0.0)
	await _wait(0.2)
	_check(_game.lift_here() == lift, "%s offers a ride at stop %d" % [lift.plan.name, stop])
	_game.hud.ride_wanted.emit(up)
	for i in 100:
		if _rider.state == Rider.State.RIDE:
			break
		await _wait(0.2)


func _until_off(longest: float) -> float:
	var seconds := 0.0
	while seconds < longest and _rider.state in [Rider.State.RIDE, Rider.State.WAIT]:
		await _wait(0.25)
		seconds += 0.25
	await _wait(0.5)
	return seconds


func _finger(index: int, at: Vector2, is_down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.position = at
	touch.pressed = is_down
	Input.parse_input_event(touch.xformed_by(get_viewport().get_final_transform()))
	await _wait(0.034)


func _slide(index: int, from: Vector2, to: Vector2, seconds: float) -> void:
	var steps := maxi(1, roundi(seconds * FPS))
	for i in steps:
		var drag := InputEventScreenDrag.new()
		drag.index = index
		drag.position = from.lerp(to, (i + 1.0) / steps)
		drag.relative = (to - from) / steps
		Input.parse_input_event(drag.xformed_by(get_viewport().get_final_transform()))
		await get_tree().physics_frame


func _flick(from: Vector2, to: Vector2) -> void:
	await _finger(5, from, true)
	await _slide(5, from, to, 0.08)
	await _finger(5, to, false)
