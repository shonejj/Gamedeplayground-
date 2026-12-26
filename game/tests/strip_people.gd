extends "res://tests/strip.gd"
## The high five and the little scenes, eight moments each. See strip.gd.


func _crowd() -> Crowd:
	return _game.get_node("Crowd")


func _clap() -> void:
	for person: Idlers.Person in _crowd()._idlers.people:
		if person.move == "stand" and not person.is_playing:
			var at := person.place.origin
			_put(Vector2(at.x, at.z + 2.0), Vector2(at.x, at.z))
			await _wait(0.5)
			_crowd()._idlers._greet(person, true)
			await _eight("clap", 1.6, 3.5, 1.4, 0.14)
			return


func _scenes() -> void:
	var seen := {}
	for person: Idlers.Person in _crowd()._idlers.people:
		if not person.is_playing or person.move in seen:
			continue
		seen[person.move] = true
		var at := person.place.origin
		_put(Vector2(at.x, at.z + 4.0), Vector2(at.x, at.z))
		await _wait(0.4)
		await _eight(person.move, 2.4, 6.0, 1.0, 0.5)
