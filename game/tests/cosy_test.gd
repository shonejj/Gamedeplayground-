extends Playing
## Resting, benches, hot chocolate, snowballs and the bell. Run with tools/check.sh.


func _things() -> Things:
	return _game.get_node("Things")


func _all(id: String) -> Array[Thing]:
	var found: Array[Thing] = []
	for list: Array in _things()._grid.values():
		for thing: Thing in list:
			if thing.id == id:
				found.append(thing)
	return found


func _go_to(at: Vector3) -> void:
	_put(Vector2(at.x, at.z), Vector2(at.x, at.z + 1.0))


## A place in the snow where the game lets you rest.
func _in_the_snow() -> void:
	Journey.learned["ski"] = true
	for flag: Dictionary in Land.places.flags:
		var at := Vector2(flag.p[0], flag.p[2]) + Vector2(12.0, 9.0)
		_put(at, at + Vector2(0, 1))
		if _things().can_rest():
			return
	_check(false, "there is a place to rest near a flag")


func test_rest_with_keys() -> void:
	_in_the_snow()
	await _wait(0.8)
	_check(not _game.hud.offers.shows("rest"), "nobody is asked to rest at once")
	await _wait(1.2)
	_check(_game.hud.offers.shows("rest"), "standing still offers a rest")
	await _tap("interact")
	await _wait(1.4)
	_check(_rider.state == Rider.State.PASTIME, "one press and you sit down")
	var hips := _game.body.figure.hips.origin.y
	_check(hips < 0.2, "in the snow, hips %.2f m high" % hips)
	await _wait(3.5)
	var repose: Repose = _game.get_node("Repose")
	_check(repose.much > 0.95 and _game.touch.modulate.a < 0.05, "words and buttons are gone")
	_check(Soundscape.calm > 0.9, "and the wind is softer")
	var before := _game.camera.position.distance_to(_rider.position)
	await _wait(10.5)
	_check(_rider.pastime.lying > 0.0, "after a while you lie back")
	var far := _game.camera.position.distance_to(_rider.position)
	_check(far > before + 1.0, "the view gets wider (%.1f m, then %.1f m)" % [before, far])
	await _wait(3.0)
	_check(_game.hud.offers.shows("angel"), "lying there you can make a snow angel")
	await _tap("interact")
	await _wait(1.0)
	_check(_rider.pastime.sweeping > 0.0, "which you do")
	var near := INF
	for i in 25:
		await _wait(0.1)
		var skis := _things()._gear.global_position
		for hand: int in [Figure.LEFT + Figure.HAND, Figure.RIGHT + Figure.HAND]:
			var at := _game.body.frame() * _game.body.figure.bones[hand].origin
			near = minf(near, Vector2(at.x - skis.x, at.z - skis.z).length())
	_check(near > 0.45, "without touching the skis (%.2f m)" % near)
	Input.action_press("move_up")
	await _wait(1.1)
	_check(_rider.state != Rider.State.PASTIME, "any push gets you up")
	await _wait(1.0)
	_check(_rider.speed() > 1.0, "and going again")
	_let_go()
	await _wait(1.0)
	_check(repose.much < 0.01, "the usual view is back")


func test_rest_with_a_finger() -> void:
	_in_the_snow()
	Keys.device = Keys.Device.TOUCH
	_game._show_touch()
	await _wait(2.0)
	var button := _game.hud.offers.button_of("rest")
	_check(button != null, "a finger gets a button, too")
	if button:
		var at := button.get_global_rect().get_center()
		await _finger(0, at, true)
		await _finger(0, at, false)
		await _wait(1.0)
	_check(_rider.state == Rider.State.PASTIME, "a tap on it and you rest")
	await _finger(1, Vector2(200, 500), true)
	await _slide(1, Vector2(200, 500), Vector2(200, 400), 0.2)
	await _wait(0.8)
	_check(_rider.state != Rider.State.PASTIME, "the stick gets you up")
	await _finger(1, Vector2(200, 400), false)
	Keys.device = Keys.Device.KEYBOARD


func test_rest_only_where_it_is_nice() -> void:
	Journey.learned["ski"] = true
	_put(Vector2(-60, -420), Vector2(-170, -640))
	for i in 40:
		var steep := _land.normal_at(_rider.position.x, _rider.position.z, 1.2).y < Things.SLOPE
		if steep:
			_check(not _things().can_rest(), "a wall is no place to sit")
			break
		_rider.position += Vector3(-4.0, 0.0, -8.0)
	_go_to(_land.ovals[0].middle)
	_check(not _things().can_rest(), "neither is the ice")


func test_every_seat_can_be_used_and_left() -> void:
	var seats := _all("sit")
	_check(seats.size() >= 12, "%d places to sit" % seats.size())
	var kinds := {}
	for seat in seats:
		_go_to(seat.at)
		await _wait(0.1)
		_check(_things().nearest(_rider.position) != null, "something to do at %s" % seat.at)
		seat.act.call()
		await _wait(2.0)
		var sits := _rider.state == Rider.State.PASTIME
		_check(sits, "sits at %s" % seat.at)
		kinds[_rider.pastime.kind] = true
		await _tap("jump")
		await _wait(0.9)
		var is_free := _rider.state != Rider.State.PASTIME and _rider.state != Rider.State.WAIT
		_check(is_free, "and gets up again")
	_check(kinds.size() == 3, "benches, tables and deck chairs: %s" % [kinds.keys()])


func test_things_stand_clear() -> void:
	var corners: CosyCorners = _things().get_child(0)
	_check(corners._taken.size() >= 9, "%d places are set up" % corners._taken.size())
	for spot in corners._taken:
		var at := Vector3(spot.x, _land.height_at(spot.x, spot.y), spot.y)
		_check(not _land.is_groomed(at), "%s is beside the runs" % at)
		_check(not corners._is_at_station(at, spot.z), "and clear of the stations")
		_check(not corners._is_under_cable(at, spot.z), "and of the cables")
		for house: Dictionary in Land.places.houses:
			var away := at.distance_to(Land.vec(house.p))
			_check(away > 4.4 * float(house.size) + spot.z, "and of a house (%.1f m)" % away)


func test_hot_chocolate() -> void:
	var stalls := _all("cocoa")
	_check(stalls.size() >= 2, "%d stalls" % stalls.size())
	for stall in stalls:
		_go_to(stall.at)
		await _wait(0.2)
		_check(_game.hud.offers.shows("cocoa"), "a stall offers hot chocolate")
		await _tap("interact")
		await _wait(2.6)
		_check(_rider.pastime.has_mug, "and there it is")
		_check(_rider.state == Rider.State.WALK, "free to walk around with it")
		var treats := _game.body.treats
		var fist := PastimePoses.fist_of(_game.body.figure, 1).origin
		var away := (_game.body.frame() * fist).distance_to(treats._mug.global_position)
		_check(away < 0.2, "the hand holds the mug (%.2f m)" % away)
		await _tap("jump")
		await _wait(0.4)
		_check(not _rider.pastime.has_mug, "a jump puts it away")
		await _wait(1.0)


func test_snowballs() -> void:
	_in_the_snow()
	var balls: Snowballs = _game.get_node("Snowballs")
	var hits: Array[Vector3] = []
	balls.burst.connect(func(at: Vector3, _way: Vector3) -> void: hits.append(at))
	var far: Array[float] = []
	for hold: float in [0.1, 1.6]:
		var from := _rider.position
		Input.action_press("trick")
		await _wait(hold)
		Input.action_release("trick")
		await _wait(5.0)
		if hits:
			far.append(hits[-1].distance_to(from))
	_check(hits.size() == 2, "two presses, two snowballs (%d)" % hits.size())
	if far.size() == 2:
		_check(far[0] > 3.0 and far[1] > far[0], "longer flies further: %.0f m, %.0f m" % far)
	var crowd: Crowd = _game.get_node("Crowd")
	var person := crowd._idlers.people[0]
	var chest := person.place.origin + Vector3.UP * 1.4
	_check(crowd.throw_at(chest, Vector3(8, 0, 0)), "a snowball meets somebody")
	_check(person.act == "wobble", "who staggers")


func test_bell() -> void:
	var bells := _all("ring")
	_check(bells.size() == 1, "one bell on the summit")
	if bells.is_empty():
		return
	_go_to(bells[0].at)
	await _wait(0.2)
	_check(_game.hud.offers.shows("ring"), "it wants to be rung")
	await _tap("interact")
	var corners: CosyCorners = _things().get_child(0)
	var most := 0.0
	var off := 0.0
	for i in 60:
		await _wait(0.1)
		most = maxf(most, absf(corners._swing))
		if _rider.pastime.pull_time() and _rider.pastime.time > 1.0:
			var hand := _game.body.frame() * PastimePoses.fist_of(_game.body.figure, 0).origin
			off = maxf(off, hand.distance_to(corners._hand_on_rope(_game.body.pastimes.pull())))
	_check(most > 0.35, "it swings (%.2f rad)" % most)
	_check(off < 0.16, "hands on the rope (%.2f m)" % off)
	await _wait(3.0)
	_check(_rider.state == Rider.State.WALK, "and then you are free")
