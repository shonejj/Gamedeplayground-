extends Playing
## The high five, the little scenes and people who notice you. Run with tools/check.sh.


func _crowd() -> Crowd:
	return _game.get_node("Crowd")


## Somebody who can clap, with open snow around them.
func _friend() -> Idlers.Person:
	for person: Idlers.Person in _crowd()._idlers.people:
		if person.move not in ["stand", "talk", "chat"] or person.is_playing:
			continue
		var at := person.place.origin
		var free := _land.deck_at(at) == null and not _land.is_ice(at)
		for k in 8:
			var around := at + Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0)) * 2.5
			around.y = _land.height_at(around.x, around.z)
			free = free and _land.touching(around, 0.6) == Vector4.ZERO
			free = free and absf(around.y - at.y) < 0.2
		if free:
			return person
	return null


## Offer a high five to the player, standing this many metres from the friend.
func _offer(from: Vector3) -> Array:
	var person := _friend()
	var at := person.place.origin
	_put(Vector2(at.x + from.x, at.z + from.z), Vector2(at.x, at.z))
	await _wait(0.5)
	var five := _crowd().five
	var heard := [false, INF]
	var hear := func(_at: Vector3) -> void:
		heard[0] = true
		heard[1] = five.gap
	five.clapped.connect(hear)
	_crowd()._idlers._greet(person, true)
	await _wait(3.5)
	five.clapped.disconnect(hear)
	return heard


func test_palms_meet() -> void:
	for how: Array in [
		["ahead", Vector3(0, 0, 2)],
		["left", Vector3(-2, 0, 0)],
		["right", Vector3(2, 0, 0)],
		["behind", Vector3(0, 0, -2)]
	]:
		var heard: Array = await _offer(how[1])
		print("  %s: clapped %s, gap %.3f" % [how[0], heard[0], heard[1]])
		_check(heard[0], "%s: the hands meet" % how[0])
		_check(heard[1] < 0.05, "%s: palm on palm (%.3f m)" % [how[0], heard[1]])


func test_no_clap_from_afar() -> void:
	var heard: Array = await _offer(Vector3(0, 0, 5))
	_check(not heard[0], "nobody claps in the air")


func test_scenes_have_room() -> void:
	var people := _crowd()._idlers.people.filter(
		func(one: Idlers.Person) -> bool: return one.is_playing
	)
	_check(people.size() > 8, "there are little scenes (%d people)" % people.size())
	var close := 0
	for i in people.size():
		for j in range(i + 1, people.size()):
			close += int(people[i].place.origin.distance_to(people[j].place.origin) < 0.5)
	_check(close == 0, "nobody stands inside another (%d)" % close)


func test_people_notice() -> void:
	var at := _friend().place.origin
	_put(Vector2(at.x, at.z + 8.0), Vector2(at.x, at.z))
	await _wait(0.3)
	_check(_crowd().cheer(_rider.position, 1.0) > 0, "people cheer")
