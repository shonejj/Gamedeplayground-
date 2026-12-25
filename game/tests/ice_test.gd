extends Playing
## Skates, the rink, the puck and everyone else on the ice. Run with tools/check.sh.


func _rink() -> Oval:
	return _land.ovals[0]


func _on_ice(x: float, z: float) -> Vector2:
	return Vector2(_rink().middle.x + x, _rink().middle.z + z)


func test_skates_go_on_by_themselves() -> void:
	_put(_spot("lakeside", 0.0, 0.0), _spot("lakeside", -66.0, 22.0))
	_check(_rider.state == Rider.State.WALK, "at the flag you stand in boots")
	var goal := Vector2(_rink().middle.x + 40.0, _rink().middle.z)
	for i in 40:
		_steer_to(goal)
		await _wait(0.1)
		if _rider.state == Rider.State.SKATE:
			break
	_check(_rider.state == Rider.State.SKATE, "a few steps on the ice and the skates are on")
	_check(_rider.on_skates and _game.body._blades[0].visible, "and there are blades to see")
	_check(_game.body.figure.skis == Figure.Skis.HIDDEN, "but no skis")


func test_skis_make_way_for_skates() -> void:
	_put(_spot("lakeside", -130.0, 120.0), _spot("lakeside", -190.0, 100.0), 17.0)
	await _wait(0.4)
	_check(_rider.state == Rider.State.SKI, "whoever comes fast keeps their skis")
	for i in 80:
		await _wait(0.25)
		if _rider.state != Rider.State.SKI:
			break
	_check(_rider.state == Rider.State.SKATE, "until they get slow")


## Sends the skaters of the rink to the lake trail, for tests in which nobody may be in the way.
func _clear_the_rink() -> void:
	var skaters: Array[Skater] = []
	for who in (_game.get_node("Crowd") as Crowd)._skiers:
		if who is Skater:
			skaters.append(who)
	var around := skaters[Crowd.SKATERS.x].loop
	for skater in skaters:
		skater.loop = around
		skater.rests = 0.0


func test_skating_glides_and_turns() -> void:
	_clear_the_rink()
	_put(_on_ice(-24, 0), _on_ice(24, 0))
	_steer_to(_on_ice(60, 0))
	await _wait(0.2)
	var top := 0.0
	var slowest := INF
	for i in 22:
		_steer_to(_flat() + Vector2(10, 0))
		await _wait(0.1)
		top = maxf(top, _rider.speed())
	_check(top > 6.0, "two seconds of pushing make %.1f m/s" % top)
	_let_go()
	var before := _rider.speed()
	var from := _flat()
	await _wait(1.0)
	_check(_rider.speed() > before * 0.7, "it glides on without a push (%.1f)" % _rider.speed())
	_check(_flat().distance_to(from) > 4.0, "a long way")
	# A tight circle at full speed.
	_put(_on_ice(0, 6), _on_ice(10, 6))
	_rider._start_skating()
	_rider.velocity = _rider.forward() * 8.0
	var turned := 0.0
	var heading := _rider.heading
	for i in 90:
		var way := _rider.velocity.rotated(Vector3.UP, 1.2)
		_steer_to(_flat() + Vector2(way.x, way.z))
		await _wait(0.034)
		turned += absf(wrapf(_rider.heading - heading, -PI, PI))
		heading = _rider.heading
		slowest = minf(slowest, _rider.speed())
	_check(turned > TAU, "a full circle takes three seconds at most (%.1f rad)" % turned)
	_check(slowest > 4.0, "and hardly costs speed (%.1f m/s)" % slowest)


func test_skating_stop() -> void:
	_clear_the_rink()
	_put(_on_ice(-20, 0), _on_ice(20, 0))
	_rider._start_skating()
	_rider.velocity = _rider.forward() * 11.0
	var from := _flat()
	var seconds := 0.0
	while _rider.speed() > 0.7 and seconds < 4.0:
		_steer_to(_flat() - Vector2(10, 0))
		await _wait(0.05)
		seconds += 0.05
	_check(seconds < 1.4, "pulling back stops you at once (%.1f s)" % seconds)
	_check(_flat().distance_to(from) < 9.0, "in %.1f m" % _flat().distance_to(from))


func test_pirouette_and_figures() -> void:
	_clear_the_rink()
	_put(_on_ice(0, 0), _on_ice(10, 0))
	_rider._start_skating()
	_rider.velocity = _rider.forward() * 6.0
	Input.action_press("trick")
	await _wait(2.2)
	_check(_rider.skating.whirled > TAU * 3.0, "%.1f turns" % (_rider.skating.whirled / TAU))
	_check(_rider.combo.latest == "Pirouette", "counts as a pirouette: " + _rider.combo.latest)
	_let_go()
	await _wait(1.0)
	_check(_rider.skating.whirl == 0.0, "it comes to an end")
	var said: Array[String] = []
	_rider.velocity = _rider.forward() * 6.0
	for side: float in [1.0, -1.0]:
		for i in 120:
			var way := _rider.velocity.rotated(Vector3.UP, side * 1.0)
			_steer_to(_flat() + Vector2(way.x, way.z))
			await _wait(0.034)
			if _rider.combo.latest not in said:
				said.append(_rider.combo.latest)
	_check("Figure Eight" in said, "one circle each way makes an eight: %s" % [said])


func test_jump_on_the_ice() -> void:
	_clear_the_rink()
	_put(_on_ice(-20, 0), _on_ice(20, 0))
	_rider._start_skating()
	_rider.velocity = _rider.forward() * 9.0
	_steer_to(_flat() + Vector2(10, 0))
	await _wait(0.2)
	await _tap("jump")
	Input.action_press("trick")
	Input.action_press("move_right")
	var highest := 0.0
	for i in 60:
		await _wait(0.034)
		highest = maxf(highest, _rider.height)
		if _rider.state != Rider.State.AIR:
			break
	_check(highest > 0.8, "off the ice (%.1f m)" % highest)
	_check(_rider.state == Rider.State.SKATE, "and back on the blades")


func test_banks_hold_and_can_be_hopped() -> void:
	var rink := _rink()
	var wall := rink.along(rink.length * 0.12)
	var out := rink.out(wall.origin)
	var inside := wall.origin - out * 4.0
	_put(Vector2(inside.x, inside.z), Vector2(wall.origin.x, wall.origin.z))
	_rider._start_skating()
	var slide := (out + wall.basis.z * -1.5).normalized()
	_rider.velocity = slide * 5.0
	for i in 12:
		await _wait(0.1)
		_check(rink.outside(_rider.position) < 0.0, "the bank keeps you on the ice")
	_put(Vector2(inside.x, inside.z), Vector2(wall.origin.x, wall.origin.z))
	_rider._start_skating()
	_rider.velocity = out * 9.0
	await _wait(1.5)
	_check(rink.outside(_rider.position) > 0.5, "with a run-up you hop over it")
	_put(Vector2(inside.x, inside.z), Vector2(wall.origin.x, wall.origin.z))
	_rider._start_skating()
	for i in 40:
		_steer_to(_flat() + Vector2(out.x, out.z) * 10.0)
		await _wait(0.1)
	_check(rink.outside(_rider.position) > 0.5, "and leaning on it gets you across as well")


func test_leave_the_ice() -> void:
	_put(_spot("lakeside", -16.0, -4.0), _spot("lakeside", 0.0, -15.0))
	var worst := 0.0
	for i in 60:
		_steer_to(_spot("lakeside", 15.0, -35.0))
		await _wait(0.1)
		worst = maxf(worst, absf(_rider.position.y - _land.floor_at(_rider.position)))
	_check(not _land.is_ice(_rider.position), "from the ice to the shore")
	_check(_rider.state in [Rider.State.WALK, Rider.State.SKI], "the skates are off")
	_check(not _rider.on_skates, "and stay off")
	_check(worst < 0.3, "always on the ground")


func _find_puck() -> Puck:
	for node in _game.find_children("*", "Node3D", true, false):
		if node is Puck:
			return node
	return null


func test_puck_scores() -> void:
	var puck := _find_puck()
	var field := _land.ovals[1]
	var here := Vector2(field.middle.x, field.middle.z)
	_put(here + Vector2(-9, 1.0), here)
	await _wait(1.5)
	puck.put_back()
	await _wait(1.5)
	_check(puck.spot().y < field.middle.y + 0.05, "the puck lies on the ice")
	_rider._start_skating()
	var hits := 0
	var before := puck.velocity
	for i in 300:
		_steer_to(Vector2(puck.spot().x, puck.spot().z))
		await _wait(0.034)
		if puck.velocity.length() > before.length() + 1.0:
			hits += 1
		before = puck.velocity
		if puck.scored > 0:
			break
	_check(hits > 0, "skating into it sends it off")
	_check(puck.scored == 1, "a goal, sooner or later")
	_let_go()
	await _wait(3.0)
	_check(puck.spot().distance_to(field.middle) < 0.6, "and it comes back to the middle")
	# Hard shots from everywhere: it never leaves the field, and never enters a net from behind.
	seed(4)
	for i in 40:
		puck.put_back()
		puck._now.y = field.middle.y
		puck.velocity = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 24.0
		await _wait(0.8)
		_check(field.outside(puck.spot()) < 0.0, "shot %d stays on the field" % i)


func test_skaters_go_round_and_react() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	var skaters := crowd._skiers.filter(func(who: Skier) -> bool: return who is Skater)
	_check(skaters.size() == 18, "%d people on the ice" % skaters.size())
	_put(_on_ice(20, 9), _on_ice(0, 0))
	await _wait(1.0)
	var jumped := 0
	for i in 240:
		var before := skaters.map(func(who: Skater) -> Vector3: return who.place.origin)
		await _wait(0.034)
		for k in skaters.size():
			var who: Skater = skaters[k]
			# Whoever is out of sight moves every sixth picture, up to 0.81 metres at once.
			if before[k].distance_to(who.place.origin) > 0.9:
				jumped += 1
			_check(_land.is_ice(who.place.origin), "everyone stays on the ice")
	_check(jumped == 0, "nobody jumps ahead (%d)" % jumped)
	var one: Skater = skaters[0]
	var way := one.velocity.normalized()
	_rider.place(one.place.origin - way * 2.5, atan2(-way.x, -way.z))
	_rider._start_skating()
	_rider.velocity = one.velocity.normalized() * (one.velocity.length() + 9.0)
	await _wait(0.5)
	_check(one.act == Skier.Act.TUMBLE, "a hard knock sends a skater down")
	await _wait(5.0)
	_check(one.is_up(), "and up again")


func test_around_the_lake() -> void:
	var trail: Array = Land.places.ice.trail
	var said := 0
	var stuck := 0.0
	var a := 0.0
	_put(Vector2(trail[0] + trail[2], trail[1]), Vector2(trail[0] + trail[2], trail[1] + 10))
	_rider._start_skating()
	Input.action_press("tuck")
	for i in 1400:
		var here := (_flat() - Vector2(trail[0], trail[1])) / Vector2(trail[2], trail[3])
		a = here.angle() + 0.09
		_steer_to(Vector2(trail[0], trail[1]) + Vector2.from_angle(a) * Vector2(trail[2], trail[3]))
		await _wait(0.1)
		if _rider.speed() < 2.0:
			stuck += 0.1
		if _rider.combo.latest == "Round the Lake":
			said = i
			break
	_check(said > 0, "a whole round counts (%.0f s)" % (said * 0.1))
	_check(stuck < 3.0, "nothing is in the way (%.1f s)" % stuck)
