extends Playing
## Do the lifts run evenly, keep clear of everything, and treat their guests well? Run with
## tools/check.sh.

const STEP := 1.0 / 90.0  # seconds between two looks, not the same as a movement step

# --- Evenly --------------------------------------------------------------------------------------


## Follows every car over a whole round in small steps: none may jump, turn on the spot or vanish.
func test_cars_run_evenly_all_the_way_round() -> void:
	for lift in _game.lifts:
		var track := lift.track
		var fastest: float = Track.FAST[lift.plan.kind]
		var jump := 0.0
		var spin := 0.0
		var jerk := 0.0
		var before := track.at(0.0)
		var turned := track.turn_at(0.0)
		var pace := -1.0
		var when := 0.0
		while when < track.lap:
			when += STEP
			var there := fposmod(when, track.lap)
			var spot := track.at(there)
			var now := spot.distance_to(before) / STEP
			jump = maxf(jump, now)
			spin = maxf(spin, absf(wrapf(track.turn_at(there) - turned, -PI, PI)) / STEP)
			if pace >= 0.0:
				jerk = maxf(jerk, absf(now - pace))
			before = spot
			turned = track.turn_at(there)
			pace = now
		var called: String = lift.plan.name
		_check(jump < fastest * 1.05, "%s: no car jumps (%.2f m/s at most)" % [called, jump])
		_check(spin < 0.6, "%s: cars turn around the wheel slowly (%.2f rad/s)" % [called, spin])
		_check(jerk < 0.5, "%s: they speed up softly (%.2f m/s at once)" % [called, jerk])
		var gap := INF
		for k in 400:
			var a := track.lap * k / 400.0
			var next := fposmod(a + lift.cars.apart, track.lap)
			gap = minf(gap, track.at(a).distance_to(track.at(next)))
		_check(gap > 4.5, "%s: cars keep apart, also in stations (%.1f m)" % [called, gap])


## What is really handed to the graphics card, picture by picture, on a screen that shows them at
## other moments than the movement steps.
func test_cars_are_drawn_without_a_jump() -> void:
	_game.camera.set_process(false)
	for lift in _game.lifts:
		_rider.place(lift.stations[0].on_deck(10.8, 0.0), 0.0)
		_game.camera.snap()
		var camera := _game.camera
		var before: Array[Transform3D] = []
		var worst := 0.0
		var tilt := 0.0
		for i in 1800:
			await get_tree().process_frame
			var fast: float = maxf(lift.rate, 1.0) * float(Track.FAST[lift.plan.kind])
			var room := fast * get_process_delta_time() * 1.3 + 0.02
			for car in lift.cars.count:
				var at := lift.cars.place_of(car, lift.shown_clock())
				if before.size() <= car:
					before.append(at)
				if i < 5:
					before[car] = at
					continue
				worst = maxf(worst, at.origin.distance_to(before[car].origin) - room)
				tilt = maxf(tilt, at.basis.y.angle_to(before[car].basis.y))
				before[car] = at
			# Look from everywhere, so that cars come near and go far away.
			if i % 3 == 0:
				camera.position = (
					lift.track.at(fposmod(i * 0.21, lift.track.lap)) + Vector3.UP * 9.0
				)
		_check(worst <= 0.0, "%s: no jump between two pictures (%.2f m)" % [lift.plan.name, worst])
		_check(tilt < 0.03, "%s: and none tips over at once (%.3f rad)" % [lift.plan.name, tilt])
		_check(lift.cars._bodies.visible_instance_count == -1, "%s: all are there" % lift.plan.name)
		var node: MultiMeshInstance3D = lift.cars.get_child(0)
		var cut := before.filter(
			func(at: Transform3D) -> bool: return not node.custom_aabb.has_point(at.origin)
		)
		_check(cut.is_empty(), "%s: none is cut away (%d)" % [lift.plan.name, cut.size()])
	_game.camera.set_process(true)


## Rider, car and view belong together in every picture.
func test_rider_stays_in_the_car() -> void:
	for i in 2:
		var lift := _game.lifts[i]
		await _ride(lift, 0, true)
		while _rider.passenger._down < 1.0:
			await get_tree().process_frame
		var worst := 0.0
		var shaken := 0.0
		var last := Vector3.ZERO
		var move := Vector3.INF
		for k in 900:
			await get_tree().process_frame
			if _rider.state != Rider.State.RIDE:
				continue
			var seat := lift.cars.mine
			var off := seat * (Cars.PLACE[lift.plan.kind] as Vector3) - _rider.visible_position
			worst = maxf(worst, off.length())
			var seen := _game.camera.global_transform.affine_inverse() * seat.origin
			if move != Vector3.INF:
				shaken = maxf(shaken, ((seen - last) - move).length())
			move = seen - last if last != Vector3.ZERO else Vector3.INF
			last = seen
		_check(worst < 0.01, "%s: rides exactly in the car (%.3f m off)" % [lift.plan.name, worst])
		_check(shaken < 0.05, "%s: and the car does not shake (%.3f m)" % [lift.plan.name, shaken])
		_rider.hop_off()
		await _wait(0.5)


# --- Clear of everything -------------------------------------------------------------------------


## The whole room a swinging car can need, compared with the ground and the rocks on it.
func test_way_is_clear_of_the_mountain() -> void:
	for lift in _game.lifts:
		var least := INF
		var where := Vector3.ZERO
		var over_run := INF
		var wide := 1.95 if lift.plan.kind == "chair" else 1.45
		var when := 0.0
		while when < lift.track.lap:
			var spot := lift.track.at(when)
			var turn := Basis(Vector3.UP, lift.track.turn_at(when))
			var free := lift.track.free_at(when)
			for lean: float in [-0.13, 0.0, 0.13]:
				for x: float in [-wide, 0.0, wide]:
					for z: float in [-1.7, 1.7]:
						var tilted := turn * Basis(Vector3.BACK, lean * free)
						var p := spot + tilted * Vector3(x, Cars.FLOOR - 0.25, z)
						var room := p.y - _land.height_at(p.x, p.z)
						if room < least:
							least = room
							where = p
						if free == 1.0 and _land.is_groomed(p):
							over_run = minf(over_run, room)
			when += 0.25
		var called: String = lift.plan.name
		_check(least > 1.2, "%s: %.1f m clear of the ground, at %s" % [called, least, where])
		_check(over_run > 6.0, "%s: high above the runs (%.1f m)" % [called, over_run])


func test_way_is_clear_of_trees() -> void:
	for lift in _game.lifts:
		var hits := 0
		var when := 0.0
		while when < lift.track.lap:
			var p := lift.track.at(when) + Vector3.UP * (Cars.FLOOR + 1.0)
			hits += int(_land._touching_tree(p, 1.7, Vector4.ZERO).z > 0.0)
			when += 0.25
		_check(hits == 0, "%s: no tree in the way (%d)" % [lift.plan.name, hits])


func test_pylons_stand_beside_runs_and_houses() -> void:
	for lift in _game.lifts:
		for support: Dictionary in lift.plan.supports:
			if support.station != "":
				continue
			var at := Land.vec(support.p)
			_check(not _land.is_groomed(at), "no pylon on a run (%s)" % at)
			_check(not _land.is_ice(Vector3(at.x, 0.0, at.z)), "nor on the ice")
			var tall: float = at.y - support.ground
			_check(tall > 8.0 and tall < 95.0, "a pylon one can believe in (%.0f m)" % tall)


# --- Guests --------------------------------------------------------------------------------------


## Down from every stop, also where the way leads across the lanes, and out again.
func test_ride_down_from_every_stop() -> void:
	for lift in _game.lifts:
		for stop in range(1, lift.stations.size()):
			await _ride(lift, stop, false)
			var here := "%s, down from stop %d" % [lift.plan.name, stop]
			_check(_rider.state == Rider.State.RIDE, here)
			Input.action_press("tuck")
			var seconds := await _until_off(140.0)
			_let_go()
			_check(
				lift.stop_at(_rider.position) == 0, "%s to the bottom (%.0f s)" % [here, seconds]
			)
			_check(_rider.state == Rider.State.WALK, "%s: free to walk" % here)
			_check(_land.solids.is_free(_rider.position, 0.3), "%s: not inside a wall" % here)


## Steps are real steps: while the feet are on the floor the body goes no faster than they do.
func test_boarding_has_no_jumps() -> void:
	for lift in _game.lifts:
		_let_go()
		_rider.place(lift.stations[0].on_deck(10.8, 0.0), 0.0)
		await _wait(0.2)
		_game.hud.ride_wanted.emit(true)
		var before := _rider.visible_position
		var most := 0.0
		var waited := 0.0
		for i in 60 * 12:
			await get_tree().process_frame
			var moved := _rider.visible_position.distance_to(before)
			before = _rider.visible_position
			if _rider.passenger.step != Passenger.Step.RIDE:
				most = maxf(most, moved * FPS)
				waited += 1.0 / FPS
			elif waited > 0.0 and _rider.passenger._down < 1.0:
				most = maxf(most, moved * FPS)
		_check(most < 11.0, "%s: walks to the car (%.1f m/s at most)" % [lift.plan.name, most])
		_check(waited < 9.0, "%s: and sits after %.0f s" % [lift.plan.name, waited])
		_rider.hop_off()


## In and out through the open door, not through the panes, and never while the cabin moves.
func test_cabin_is_entered_through_its_door() -> void:
	var lift := _game.lifts[0]
	for trip: Array in [[0, true], [1, true], [1, false], [2, false]]:
		_let_go()
		_rider.place(lift.stations[trip[0]].on_deck(12.0, -3.0), 0.0)
		_game.hud.ride_wanted.emit(trip[1])
		var aside := 0.0  # how far from the middle of the opening, which is 1.32 m wide
		var moved := 0.0
		var shut := 1.0
		var hurried := false
		for i in 60 * 150:
			await get_tree().process_frame
			if _rider.passenger.step == Passenger.Step.NONE and i > 60:
				break
			if lift.car < 0 or _rider.passenger.step == Passenger.Step.WAIT:
				continue
			if _rider.passenger.step == Passenger.Step.RIDE and not hurried:
				hurried = true
				Input.action_press("tuck")
			var car := lift.cars.mine
			var p := car.affine_inverse() * _rider.visible_position
			if absf(p.x) > 0.85 and absf(p.x) < 1.75 and absf(p.z) < 2.2:
				aside = maxf(aside, absf(p.z))
				moved = maxf(moved, lift.rate)
				shut = minf(shut, lift.cars.openness(lift.moment_of(lift.car)))
		var here := "from stop %d %s" % [trip[0], "up" if trip[1] else "down"]
		_check(aside < 0.35, "%s: through the middle of the door (%.2f m off)" % [here, aside])
		_check(moved == 0.0, "%s: while the cabin stands still" % here)
		_check(shut > 0.98, "%s: and the door is open (%.2f)" % [here, shut])


func test_one_press_leaves_at_a_stop_on_the_way() -> void:
	var lift := _game.lifts[0]
	await _ride(lift, 0, true)
	while lift.track.until(lift.moment_of(lift.car), lift.boarding(1, true)) > 3.5:
		await _wait(0.05)
	await _tap("jump")
	await _until_off(20.0)
	_check(lift.stop_at(_rider.position) == 1, "out at the hut half way (%s)" % _rider.position)


## Cars in a station push people aside, and nobody can stand inside one.
func test_cars_and_people_on_a_platform() -> void:
	for lift in _game.lifts:
		_let_go()
		var spot := lift.stations[0].on_deck(3.4, 2.0)
		_rider.place(spot, 0.0)
		var deep := 0.0
		for i in 60 * 14:
			await get_tree().physics_frame
			var p: Vector3
			for car in lift.cars.count:
				p = lift.car_transform(car).affine_inverse() * _rider.position
				if absf(p.y) < 9.0 and i > 60:
					deep = maxf(deep, minf(1.2 - absf(p.x), 1.4 - absf(p.z)))
		_check(deep <= 0.0, "%s: nobody stands inside a car (%.2f m)" % [lift.plan.name, deep])
