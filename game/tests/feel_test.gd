extends Playing
## Is it easy to play? Fingers, getting on a lift, bumping into people, and nowhere to get stuck.
## Run with tools/check.sh.

# --- Getting on a lift ----------------------------------------------------------------------------


## From every side of every station, by foot and on skis: one press and the ride begins.
func test_board_the_gondola_from_anywhere() -> void:
	await _board_from_anywhere(_game.lifts[0])


func test_board_the_chair_from_anywhere() -> void:
	await _board_from_anywhere(_game.lifts[1])


func _board_from_anywhere(lift: Lift) -> void:
	var longest := 0.0
	for stop in lift.stations.size():
		var middle := lift.stations[stop].on_deck(5.0, 0.0)
		for side in 8:
			var away := Vector2.from_angle(side * TAU / 8.0) * 27.0
			var at := Vector2(middle.x, middle.z) + away
			_put(at, Vector2(middle.x, middle.z), 7.0 if side % 2 == 0 else 0.0)
			await _wait(0.1)
			var here := "%s, stop %d, side %d" % [lift.plan.name, stop, side]
			_check(_game.lift_here() == lift, "%s offers a ride" % here)
			if _game.lift_here() != lift:
				continue
			_game.hud.ride_wanted.emit(lift.goes_up_from(stop))
			var seconds := 0.0
			while seconds < 25.0 and _rider.state != Rider.State.RIDE:
				await _wait(0.1)
				seconds += 0.1
			_check(
				_rider.state == Rider.State.RIDE,
				"%s: aboard (at %s)" % [here, lift.stations[stop].seen_from(_rider.position)]
			)
			longest = maxf(longest, seconds)
			if _rider.state == Rider.State.RIDE:
				_rider.hop_off()
	print("  %s: aboard after %.0f s at most" % [lift.plan.name, longest])


# --- Ways out -------------------------------------------------------------------------------------


func test_ways_out_when_stuck() -> void:
	var lost := _spot("owl", 110.0, -50.0)
	_put(lost, lost + Vector2(0, 10))
	await _wait(0.5)
	_check(not _game.hud.offers.shows("rescue"), "no way out is offered to somebody at ease")
	# Pushing against something for a while, here by being held in place.
	for i in 80:
		_game.rider.place(Vector3(lost.x, _land.height_at(lost.x, lost.y), lost.y), 0.0)
		Input.action_press("move_up")
		await _wait(0.1)
	_check(_game.hud.offers.shows("rescue"), "after a while the game offers a way out")
	_let_go()
	_game.hud.offers.take("rescue")
	await _wait(2.0)
	_check(_near_flag("highdeck"), "it leads back to the last flag")
	_check(not _game.hud.offers.shows("rescue"), "and is gone")
	_check(_game._veil._white.modulate.a < 0.01, "the picture is clear again")


func test_ways_out_by_map() -> void:
	Journey.reach("highdeck")
	Journey.reach("lake")
	for state: String in ["walk", "ride", "glide"]:
		_put(_spot("village", 0.0, -30.0), _spot("village", 0.0, -100.0))
		if state == "ride":
			await _ride(_game.lifts[1], 0, true)
		elif state == "glide":
			_put(_spot("highdeck", 0.0, 35.0), _spot("highdeck", 100.0, 235.0), 12.0, 60.0)
			await _wait(0.3)
			await _tap("jump")
			await _wait(1.0)
		_game._open_map()
		_check(get_tree().paused, "the map stops the game")
		_game.map._pick("owl")
		_check(not _game.map._travel.visible, "no way to a flag nobody has been to")
		_game.map._pick("lake")
		_check(_game.map._travel.visible, "but to one that flies already")
		_game.map._on_travel()
		await get_tree().create_timer(2.0).timeout
		_check(not get_tree().paused, "the game goes on")
		_check(_near_flag("lake"), "from %s: at the lake (%s)" % [state, _rider.position])
		_check(_rider.state in [Rider.State.WALK, Rider.State.SKI], "on the ground")
	_put(_spot("base", -130.0, 85.0), _spot("base", -130.0, -15.0))
	Journey.last_flag = "owl"
	_game.menu.open()
	_game.menu._on_back()
	await get_tree().create_timer(2.0).timeout
	_check(_near_flag("owl"), "and the menu leads back to the last flag")


func _near_flag(id: String) -> bool:
	for flag: Dictionary in Land.places.flags:
		if flag.id == id:
			return _rider.position.distance_to(Land.vec(flag.p)) < 8.0
	return false


# --- Fingers -------------------------------------------------------------------------------------


func test_touch_stick_appears_under_the_thumb() -> void:
	_put(_spot("village", 0.0, -30.0), _spot("village", 0.0, -100.0))
	await _finger(0, Vector2(300, 420), true)
	await _slide(0, Vector2(300, 420), Vector2(370, 420), 0.2)
	_check(Input.get_action_strength("move_right") > 0.7, "the thumb pushes to the right")
	await _wait(0.5)
	_check(_rider.speed() > 3.0, "and the rider walks (%.1f)" % _rider.speed())
	await _slide(0, Vector2(370, 420), Vector2(460, 420), 0.2)
	await _slide(0, Vector2(460, 420), Vector2(330, 420), 0.2)
	_check(Input.get_action_strength("move_left") > 0.5, "the stick comes along with the thumb")
	await _finger(0, Vector2(330, 420), false)
	_check(
		Input.get_vector("move_left", "move_right", "move_up", "move_down").length() < 0.01,
		"let go"
	)


func test_touch_drag_looks_around() -> void:
	_put(_spot("village", 0.0, -30.0), _spot("village", 0.0, -100.0))
	await _wait(0.3)
	var before := _game.camera.yaw
	await _finger(3, Vector2(900, 300), true)
	await _slide(3, Vector2(900, 300), Vector2(1100, 300), 0.6)
	var turned := wrapf(_game.camera.yaw - before, -PI, PI)
	_check(absf(turned) > 0.7, "dragging turns the view (%.2f)" % turned)
	await _wait(1.0)
	var held := wrapf(_game.camera.yaw - before - turned, -PI, PI)
	_check(absf(held) < 0.05, "and it stays there while the finger rests (%.2f)" % held)
	await _finger(3, Vector2(1100, 300), false)
	var zoom := _game.camera.zoom
	await _finger(1, Vector2(800, 300), true)
	await _finger(2, Vector2(900, 300), true)
	await _slide(2, Vector2(900, 300), Vector2(1100, 300), 0.4)
	_check(_game.camera.zoom < zoom * 0.7, "two fingers apart: closer (%.2f)" % _game.camera.zoom)
	await _finger(1, Vector2(800, 300), false)
	await _finger(2, Vector2(1100, 300), false)


func test_landing_backwards_swings_around() -> void:
	var spot := _on_run("Long Ribbon", 0.3)
	_put(spot[0], spot[1], 14.0)
	await _wait(0.4)
	await _tap("jump")
	await _wait(0.1)
	_check(_rider.state == Rider.State.AIR, "jumped")
	_rider.spin = PI * 0.9
	_rider._whirl.x = PI * 0.9
	var most := 0.0
	await _wait(0.1)
	var before := _game.body._frame.global_basis.get_euler().y
	for i in 150:
		await get_tree().process_frame
		var now := _game.body._frame.global_basis.get_euler().y
		most = maxf(most, absf(wrapf(now - before, -PI, PI)))
		before = now
	_check(_rider.state == Rider.State.SKI, "landed and skis on")
	_check(most < 0.7, "the body never flips around in one picture (%.2f)" % most)
	var off := wrapf(_rider.visible_heading - _rider.heading, -PI, PI)
	_check(absf(off) < 0.1, "and ends up facing where it goes (%.2f)" % off)


func test_touch_menu_fits_fingers() -> void:
	var before: int = Keys.device
	Keys.device = Keys.Device.TOUCH
	_game.menu.open()
	await get_tree().process_frame
	# How it looks in windows of all shapes: front_test.
	var shown := 0
	for button: Button in _game.menu._front.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			shown += 1
			_check(button.size.y >= 74.0, "%s is big enough (%s)" % [button.name, button.size])
	_check(shown >= 6, "all buttons are there (%d)" % shown)
	var box: Vector2 = _game.menu._front.size
	_check(box.y < 640.0 and box.x < 1000.0, "and fit on a phone (%s)" % box)
	_game.menu.close()
	Keys.device = before


func test_touch_flicks_jump_fly_and_spin() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 14.0)
	await _wait(0.3)
	await _flick(Vector2(900, 400), Vector2(905, 290))
	await _wait(0.1)
	_check(_rider.state == Rider.State.AIR, "a flick up jumps")
	await _flick(Vector2(900, 400), Vector2(780, 395))
	await _wait(0.2)
	_check(absf(_rider.spin) > 0.8, "a flick sideways spins (%.1f)" % _rider.spin)
	_put(_spot("crown", 170.0, 40.0), _spot("highdeck", 0.0, -65.0), 14.0, 60.0)
	await _wait(0.1)
	await _flick(Vector2(900, 400), Vector2(905, 290))
	await _wait(0.1)
	_check(_rider.state == Rider.State.GLIDE, "in the air a flick up opens the wing")
	await _wait(0.5)
	await _flick(Vector2(900, 300), Vector2(905, 420))
	await _wait(0.1)
	_check(_rider.state == Rider.State.AIR, "and a flick down folds it")


## With one thumb on the stick, the other one must still be able to press everything.
func test_touch_second_finger_rides_the_lift() -> void:
	var door := _game.lifts[0].stations[0].on_deck(11.0, 0.0)
	_put(Vector2(door.x, door.z), Vector2.ZERO)
	await _finger(0, Vector2(300, 420), true)
	await _wait(0.2)
	var button := _game.hud.offers.button_of("ride_up")
	_check(button != null, "the button is there")
	var at := button.get_global_rect().get_center()
	await _finger(1, at, true)
	await _finger(1, at, false)
	_check(_rider.state == Rider.State.WAIT, "a second finger asks for a ride")
	await _finger(0, Vector2(300, 420), false)
	var jump: Vector2 = _game.touch.get("_knobs")[0].at
	await _finger(4, jump, true)
	_check(Input.is_action_pressed("jump"), "the big button is pressed")
	await _finger(4, jump, false)
	_check(not Input.is_action_pressed("jump"), "and let go")


func test_touch_on_a_turned_page() -> void:
	var screen := get_viewport().get_visible_rect().size
	var turn := Page.turn(screen)
	_check((turn * Vector2(screen.x, 0.0)).is_equal_approx(Vector2.ZERO), "top right is top left")
	_check((turn * Vector2(0.0, screen.y)).is_equal_approx(screen), "bottom left is bottom right")
	Page.is_turned = true
	var there := Vector2(300, 420)
	var before := _game.camera.yaw
	await _finger(0, turn.affine_inverse() * there, true)
	var stick: Vector2 = _game.touch.get("_base")
	_check(stick.distance_to(there) < 1.0, "the stick appears under the thumb (%s)" % stick)
	await _finger(0, turn.affine_inverse() * there, false)
	Page.is_turned = false
	_check(is_equal_approx(before, _game.camera.yaw), "nothing else moves")


# --- Other people --------------------------------------------------------------------------------


func _meet_skier(faster: float) -> Skier:
	var crowd: Crowd = _game.get_node("Crowd")
	var skier: Skier = crowd._skiers[5]
	skier.along = 200.0
	skier.pass_by(0.0, _land)
	var at := skier.place.origin
	var way := -skier.place.basis.z.normalized()
	# Close behind: with more time they step aside, and it is only a touch.
	var from := at - way * maxf(faster * 0.25, 2.0)
	_put(Vector2(from.x, from.z), Vector2(at.x, at.z), skier.pace + faster)
	return skier


func test_people_fast_crash_knocks_both_down() -> void:
	for i in 3:
		var skier := _meet_skier(10.0 + i * 2.0)
		var knocked := [0]
		var count := func(_at: Vector3, _push: Vector3) -> void: knocked[0] += 1
		_game.get_node("Crowd").knocked.connect(count)
		var both := false
		for k in 90:
			var at := skier.place.origin + skier.velocity * 0.2
			if _rider.state == Rider.State.SKI and skier.is_up():
				_steer_to(Vector2(at.x, at.z))
			else:
				_let_go()
			await _wait(0.02)
			both = both or (_rider.state == Rider.State.FALL and not skier.is_up())
		_game.get_node("Crowd").knocked.disconnect(count)
		_check(both, "at %d m/s more, both end up in the snow" % (10 + i * 2))
		_check(knocked[0] == 1, "once (%d)" % knocked[0])
		var low := _rider.position.distance_to(skier.place.origin)
		_check(low < 14.0, "not far from each other (%.1f m)" % low)
		await _wait(3.2)
		_check(_rider.state != Rider.State.FALL, "the player gets up")
		_check(skier.is_up(), "and so does the other one")
		var before := skier.along
		await _wait(3.0)
		_check(skier.along > before + 5.0, "who skis on (%.1f m)" % (skier.along - before))


func test_people_soft_touch_only_wobbles() -> void:
	var skier := _meet_skier(4.0)
	var wobbled := false
	var has_fallen := false
	for k in 90:
		await _wait(0.02)
		wobbled = wobbled or skier.act == Skier.Act.WOBBLE
		has_fallen = has_fallen or _rider.state == Rider.State.FALL
		var at := skier.place.origin
		if wobbled:
			_let_go()  # turning back into them would be a crash
		else:
			_steer_to(Vector2(at.x, at.z))
	_let_go()
	_check(not has_fallen, "nobody falls")
	_check(wobbled, "a push makes them wobble")
	_check(skier.is_up(), "but not fall")


func test_people_make_way() -> void:
	# Stand in the middle of a run and count who runs into you.
	var line: Array = Land.places.runs["Long Ribbon"]
	_put(_point(line[40]), _point(line[41]), 0.0)
	_rider.set_physics_process(false)
	var crowd: Crowd = _game.get_node("Crowd")
	var passed := {}
	var touched := {}
	for k in 60 * 40:
		await get_tree().physics_frame
		for skier in crowd._skiers:
			var away := skier.place.origin.distance_to(_rider.position)
			if away < 12.0:
				passed[skier] = true
			if not skier.is_up() or skier.act == Skier.Act.WOBBLE:
				touched[skier] = true
	_rider.set_physics_process(true)
	_check(passed.size() >= 3, "people come past (%d)" % passed.size())
	_check(touched.size() <= passed.size() / 5, "and ski around you (%d hit)" % touched.size())


func test_people_standing_about_can_be_pushed_and_knocked_over() -> void:
	var idlers: Idlers = _game.get_node("Crowd")._idlers
	var person: Idlers.Person
	for one in idlers.people:
		var at := one.place.origin
		var is_alone := idlers.people.all(
			func(other: Idlers.Person) -> bool:
				return other == one or other.place.origin.distance_to(at) > 3.0
		)
		if is_alone and _land.deck_at(at + Vector3.UP) == null:
			person = one
			break
	for hard: float in [3.0, 12.0]:
		var at := person.place.origin
		var from := at + Vector3(0, 0, hard * 0.35 + 1.0)
		_put(Vector2(from.x, from.z), Vector2(at.x, at.z), hard)
		if hard < 5.0:
			_rider.state = Rider.State.WALK
			Input.action_press("move_up")
			_steer_to(Vector2(at.x, at.z))
		var acts := {}
		for k in 60:
			await _wait(0.02)
			acts[person.act] = true
		_let_go()
		_check(person.place.origin.distance_to(at) > 0.2, "they give way (%s)" % [acts.keys()])
		_check(("tumble" in acts) == (hard > 5.0), "and only fall when it was fast")
		_put(Vector2(at.x, at.z) + Vector2(12, 0), Vector2(at.x, at.z), 0.0)
		await _wait(6.0)
		_check(not person.is_loose, "then stand there again")


# --- Smooth movement ------------------------------------------------------------------------------


## Skis down among the others and looks at everybody in view: from one picture to the next they go
## on as before, wherever they are and whoever comes closer or falls behind.
func test_people_in_view_move_evenly() -> void:
	var skiers: Array[Skier] = _game.get_node("Crowd")._skiers
	var line: Array = Land.places.runs["Long Ribbon"]
	_put(Vector2(line[2][0], line[2][2]), Vector2(line[4][0], line[4][2]), 8.0)
	Input.action_press("move_up")
	await _wait(0.5)
	var seen := {}  # skier: [place, step] of the last picture
	var looked := 0
	var jumps := 0
	var worst := 0.0
	for i in 500:
		await get_tree().process_frame
		for skier in skiers:
			if not skier.is_seen:
				seen.erase(skier)
				continue
			var at := skier.place.origin
			var before: Array = seen.get(skier, [])
			var step: Vector3 = at - before[0] if before else Vector3.INF
			if before and before[1] != Vector3.INF:
				var off := (step as Vector3).distance_to(before[1])
				looked += 1
				jumps += int(off > 0.05)
				worst = maxf(worst, off)
			seen[skier] = [at, step]
	_let_go()
	print("  %d looks, %d jumps, worst %.2f m" % [looked, jumps, worst])
	_check(looked > 2000, "there are people in view (%d looks)" % looked)
	_check(jumps * 1000 < looked, "they move evenly (%d jumps of %d)" % [jumps, looked])


## An average that looks fine can hide that every third picture comes late.
func test_late_pictures_count() -> void:
	var even := PackedFloat32Array()
	var mixed := PackedFloat32Array()
	for i in 90:
		even.append(1.0 / 60.0)
		mixed.append(1.0 / 30.0 if i % 3 == 0 else 1.0 / 60.0)
	_check(Quality.pace_of(even).z == 0.0, "nothing is late in an even row")
	var pace := Quality.pace_of(mixed)
	_check(absf(pace.z - 1.0 / 3.0) < 0.02, "every third picture is late (%.2f)" % pace.z)
	_check(pace.x < Quality.SLOW and pace.z > Quality.LATE, "though the average is fine")
