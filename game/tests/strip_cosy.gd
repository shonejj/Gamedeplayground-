extends "res://tests/strip.gd"
## Sitting, lying, drinking, throwing and ringing, eight moments each. See strip.gd.


func _things() -> Things:
	return _game.get_node("Things")


func _thing(id: String, which := 0) -> Thing:
	var found: Array[Thing] = []
	for list: Array in _things()._grid.values():
		for thing: Thing in list:
			if thing.id == id:
				found.append(thing)
	return found[which % found.size()] if found else null


func _corners() -> CosyCorners:
	return _things().get_child(0) as CosyCorners


## A place in the snow with a view, a little below a flag.
func _somewhere() -> void:
	for flag: Dictionary in Land.places.flags:
		var at := Vector2(flag.p[0], flag.p[2]) + Vector2(12.0, 9.0)
		_put(at, at + Vector2(0, 1))
		if _things().can_rest():
			return


func _seat_of(kind: Pastime.Kind) -> void:
	for list: Array in _things()._grid.values():
		for thing: Thing in list:
			if thing.id != "sit":
				continue
			_put(Vector2(thing.at.x, thing.at.z), Vector2(thing.at.x, thing.at.z + 1.0))
			thing.act.call()
			if _rider.pastime.kind == kind:
				return


func _sit() -> void:
	_somewhere()
	await _wait(0.3)
	_things().rest()
	await _wait(0.3)
	await _eight("sit", 2.2, 4.0, 1.0, 0.17)


func _sitting() -> void:
	_somewhere()
	_things().rest()
	await _wait(2.5)
	await _eight("sitting", 2.4, 4.0, 1.2, 2.9)


func _lie() -> void:
	_somewhere()
	_things().rest()
	await _wait(2.5)
	_rider.pastime.lie_back()
	await _eight("lie", 2.2, 4.0, 1.6, 0.42)


func _angel() -> void:
	_somewhere()
	_things().rest()
	await _wait(2.0)
	_rider.pastime.lie_back()
	await _wait(2.6)
	_rider.pastime.make_angel()
	await _eight("angel", 0.9, 1.6, 4.0, 0.55)


func _up() -> void:
	_somewhere()
	_things().rest()
	await _wait(2.0)
	_rider.pastime.lie_back()
	await _wait(3.0)
	_rider.pastime.leaving = 0.0
	await _eight("up", 2.2, 4.0, 1.2, 0.11)


func _bench() -> void:
	_seat_of(Pastime.Kind.BENCH)
	await _wait(0.5)
	await _eight("bench", 2.4, 4.4, 1.2, 0.2)


func _benched() -> void:
	_seat_of(Pastime.Kind.BENCH)
	await _wait(2.5)
	await _eight("benched", 2.5, 4.2, 1.0, 2.6)


func _table() -> void:
	_seat_of(Pastime.Kind.TABLE)
	await _wait(0.3)
	await _eight("table", 2.2, 4.4, 1.4, 0.4)


func _chair() -> void:
	_seat_of(Pastime.Kind.CHAIR)
	await _wait(0.4)
	await _eight("chair", 2.2, 4.6, 1.6, 0.42)


func _chair_mug() -> void:
	_rider.pastime.has_mug = true
	_seat_of(Pastime.Kind.CHAIR)
	_rider.pastime.has_mug = true
	await _wait(3.0)
	await _eight("chair_mug", 2.2, 4.2, 1.4, 1.0)


func _cocoa() -> void:
	var thing := _thing("cocoa")
	_put(Vector2(thing.at.x, thing.at.z), Vector2(thing.at.x + 1.0, thing.at.z))
	thing.act.call()
	await _wait(0.6)
	await _eight("cocoa", 0.9, 4.2, 1.3, 0.22)


func _drink() -> void:
	_somewhere()
	_rider.pastime.has_mug = true
	await _wait(5.4)
	await _eight("drink", 2.5, 3.0, 1.0, 0.34)


func _throw() -> void:
	_somewhere()
	Input.action_press("trick")
	await _wait(0.03)
	await _eight("throw", 2.0, 4.6, 1.0, 0.13)
	Input.action_release("trick")
	await _eight("thrown", 2.0, 4.6, 1.0, 0.05)


func _bell() -> void:
	var thing := _thing("ring")
	_put(Vector2(thing.at.x, thing.at.z), Vector2(thing.at.x, thing.at.z + 1.0))
	thing.act.call()
	await _wait(0.6)
	await _eight("bell", 2.0, 7.0, 1.2, 0.27)
