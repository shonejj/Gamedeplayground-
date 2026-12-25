extends Playing
## Softly moving things must move evenly on every screen: also with 90, 120 or 144 pictures a second
## and when every picture takes a different time. Run with tools/check.sh.

## Seconds of the game per picture, as a part of 1/60. 0 stands for a different time every picture.
const PACES := {"60": 1.0, "90": 60.0 / 90.0, "120": 0.5, "144": 60.0 / 144.0, "uneven": 0.0}
const SHAKY := 0.45  # a change of speed from one picture to the next, compared with the usual speed

var _random := RandomNumberGenerator.new()


func test_soft_things_move_evenly() -> void:
	# A bridge moves with the steps of the rider and is drawn in between. Those steps keep their pace
	# here whatever the time scale: start this test with --fixed-fps 144 to see it on a fast screen.
	await _watch("a bridge", "60", _step_on_bridge, _bridge)
	for pace: String in PACES:
		await _watch("the wing", pace, _fly, func() -> Vector3: return _game.body._swing.at)
		await _watch("a pole", pace, _knock_pole, _pole)
		var flyer: Crowd.Flyer = (_game.get_node("Crowd") as Crowd)._flyers[0]
		await _watch(
			"another wing",
			pace,
			func() -> void: pass,
			func() -> Vector3: return flyer.node.position
		)
	Engine.time_scale = 1.0


## Follows a thing for a second and a half, picture by picture.
func _watch(what: String, pace: String, begin: Callable, place: Callable) -> void:
	Engine.time_scale = 1.0
	_let_go()
	await begin.call()
	var before: Vector3 = place.call()
	var last := Vector3.INF
	var speeds := 0.0
	var changes := 0.0
	var time := 0.0
	var delta := get_process_delta_time()
	while time < 1.5:
		Engine.time_scale = PACES[pace] if PACES[pace] > 0.0 else _random.randf_range(0.35, 1.8)
		# This arrives before anything has moved in the new picture: what is to be seen now took the
		# time of the picture before.
		await get_tree().process_frame
		time += delta
		var now: Vector3 = place.call()
		var speed := (now - before) / delta
		if last != Vector3.INF:
			speeds += speed.length_squared()
			changes += (speed - last).length_squared()
		last = speed
		before = now
		delta = get_process_delta_time()
	var shaky := sqrt(changes / maxf(speeds, 1e-9))
	print("  soft: %-12s at %-6s changes its speed by %3.0f %%" % [what, pace, shaky * 100.0])
	_check(speeds > 1e-6 and shaky < SHAKY, "%s moves evenly at %s (%.2f)" % [what, pace, shaky])


func _fly() -> void:
	_put(_spot("highdeck", 20.0, 5.0), _spot("highdeck", 20.0, 300.0), 14.0, 60.0)
	_rider._open_wing()
	await _wait(0.4)
	Input.action_press("move_down")
	Input.action_press("move_right")
	await _wait(0.3)


func _knock_pole() -> void:
	var gates := _gates()
	gates._knock(3, Vector3(9.0, 0.0, 4.0))
	await _wait(0.05)


func _pole() -> Vector3:
	return _gates()._bend[3].at


func _gates() -> Gates:
	for node in _game.find_children("*", "Node3D", true, false):
		if node is Gates and (node as Gates).model == "slalom":
			return node
	return null


func _step_on_bridge() -> void:
	var bridge := _find_bridge()
	var way := Vector3.BACK.rotated(Vector3.UP, bridge.deck.yaw)
	var at := bridge.deck.centre - way * 4.0
	at.y = bridge.deck.height(at)
	_rider.place(at, atan2(-way.x, -way.z))
	await _wait(0.1)


func _bridge() -> Vector3:
	var bend: PackedVector2Array = _find_bridge()._rope.get_shader_parameter("bend")
	return Vector3(bend[16].x, bend[16].y, 0.0)


func _find_bridge() -> Bridge:
	for node in _game.find_children("*", "Node3D", true, false):
		if node is Bridge:
			return node
	return null
