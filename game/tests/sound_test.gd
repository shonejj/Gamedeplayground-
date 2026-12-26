extends Playing
## Every place sounds different, and nothing starts or stops with a jump. Run with tools/check.sh.


func _sound() -> Soundscape:
	for node in _game.find_children("*", "Node3D", true, false):
		if node is Soundscape:
			return node
	return null


## The air loop that is loudest.
func _loudest() -> String:
	var best := ""
	var most := 0.0
	for id: String in _sound().level:
		if id.begins_with("air_") and _sound().level[id] > most:
			best = id
			most = _sound().level[id]
	return best


func test_each_place() -> void:
	var places := {
		"air_summit": _spot("crown", 0.0, 4.0),
		"air_lake": Vector2(_land.ovals[0].middle.x, _land.ovals[0].middle.z),
	}
	var bridge: Dictionary = Land.places.bridges[0]
	var middle := Land.vec(bridge.a).lerp(Land.vec(bridge.b), 0.5)
	places.air_gorge = Vector2(middle.x, middle.z)
	for id: String in places:
		var at: Vector2 = places[id]
		_put(at, at + Vector2(0, 1))
		await _wait(5.0)
		_check(_loudest() == id, "%s is loudest there (%s)" % [id, _loudest()])


func test_no_jumps() -> void:
	var at := _spot("crown", 0.0, 4.0)
	_put(_spot("village", 0.0, 0.0), at)
	await _wait(4.0)
	_put(at, at + Vector2(0, 1))
	var before: Dictionary = _sound().level.duplicate()
	var worst := 0.0
	for i in 240:
		await get_tree().process_frame
		for id: String in _sound().level:
			if id.begins_with("air_"):
				worst = maxf(worst, absf(_sound().level[id] - before[id]))
		before = _sound().level.duplicate()
	_check(worst < 0.03, "the air changes softly (%.4f)" % worst)
