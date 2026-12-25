extends Playing
## Everything to ride down on: each runs differently, all of them get you down, and the tricks
## count. Run with tools/check.sh.


func _take(id: String) -> void:
	Journey.settings.gear = id
	Journey.settings.goofy = false
	_game.apply_settings()


func _reset() -> void:
	super()
	_take("skis")


## Down a run from top to bottom. Returns metres per second on average, or 0 when it did not end.
func _ride_down(id: String, title: String) -> float:
	_take(id)
	var line: Array = Land.places.runs[title]
	_put(Vector2(line[0][0], line[0][2]), Vector2(line[3][0], line[3][2]))
	var k := 0
	var seconds := 0.0
	var stuck := 0.0
	var fastest := 0.0
	while k < line.size() - 3 and seconds < 300.0:
		for i in range(k, mini(k + 8, line.size())):
			if _flat().distance_to(_point(line[i])) < _flat().distance_to(_point(line[k])):
				k = i
		_steer_to(_point(line[mini(k + 2, line.size() - 1)]))
		await _wait(0.1)
		seconds += 0.1
		stuck += 0.1 if _rider.speed() < 1.0 else 0.0
		fastest = maxf(fastest, _rider.speed())
	var pace := (line.size() - 1) * 12.0 / seconds
	print("  %s down %s: %.1f m/s, %.1f at most, %.1f s still" % [id, title, pace, fastest, stuck])
	_check(k >= line.size() - 3, "%s gets down %s" % [id, title])
	_check(stuck < 6.0, "%s keeps moving (%.1f s)" % [id, stuck])
	_check(fastest < 40.0, "%s stays under control" % id)
	return pace


func test_runs_long() -> void:
	var pace := {}
	for gear in Gear.all():
		pace[gear.id] = await _ride_down(gear.id, "Long Ribbon")
	_check(pace.skis > pace.surfer, "skis are quicker than a powder surfer on a groomed run")


func test_runs_steep() -> void:
	for gear in Gear.all():
		await _ride_down(gear.id, "Moonlight")


## How fast it gets in a few seconds straight down the same slope.
func _run_straight(id: String, at: Vector2, to: Vector2) -> float:
	_take(id)
	_put(at, to, 8.0)
	for i in 25:
		_steer_to(_flat() + (to - at))
		await _wait(0.1)
	return Vector2(_rider.velocity.x, _rider.velocity.z).length()


func test_snow_suits_one_or_the_other() -> void:
	var spot := _on_run("Moonlight", 0.4)
	var firm := {}
	var deep := {}
	for gear in Gear.all():
		firm[gear.id] = await _run_straight(gear.id, spot[0], spot[1])
		deep[gear.id] = await _run_straight(gear.id, Vector2(-230, -330), Vector2(-330, -260))
	print("  groomed %s\n  deep %s" % [firm, deep])
	_check(firm.skis >= firm.snowboard, "skis are the fastest on a groomed run")
	_check(firm.snowboard > firm.skis - 2.0, "a snowboard is hardly slower")
	_check(firm.sledge > firm.surfer, "a sledge likes it firm")
	for id: String in ["skis", "snowboard", "sledge"]:
		_check(deep.surfer > deep[id], "nothing beats the powder surfer in deep snow (%s)" % id)
	_check(deep.sledge < deep.skis, "where a sledge sinks in")


func test_turning_feels_different() -> void:
	var spot := _on_run("Long Ribbon", 0.3)
	var late := {}
	for gear in Gear.all():
		_take(gear.id)
		_put(spot[0], spot[1], 15.0)
		await _wait(0.3)
		var before := _rider.heading
		var way := _rider.forward().rotated(Vector3.UP, 1.2)
		var seconds := 0.0
		while absf(wrapf(_rider.heading - before, -PI, PI)) < 0.6 and seconds < 3.0:
			_steer_to(_flat() + Vector2(way.x, way.z) * 20.0)
			await _wait(1.0 / FPS)
			seconds += 1.0 / FPS
		late[gear.id] = seconds
	print("  seconds to turn: %s" % late)
	_check(late.skis < late.snowboard, "one long edge answers later than two skis")
	_check(late.snowboard < late.surfer, "and a powder surfer draws long slow curves")
	_check(late.surfer < 1.6, "which still come when asked for")


# --- Snowboard -----------------------------------------------------------------------------------


func _jump_from(id: String, high: float) -> void:
	_take(id)
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 14.0, high)


func _until_landed() -> void:
	for i in 80:
		if _rider.state != Rider.State.AIR:
			break
		await _wait(0.05)


func test_half_turn_lands_switch() -> void:
	_jump_from("snowboard", 7.0)
	await _wait(0.1)
	var before := _game.body.ride.side()
	_rider.whirl(Vector2(1, 0))
	await _wait(0.5)
	_check(absf(_rider.spin - PI) < 0.05, "a flick is half a turn (%.2f)" % _rider.spin)
	var node := _game.body.ride.node
	await _until_landed()
	_check(_rider.state == Rider.State.SKI, "which lands on the board")
	_check("Backside 180" in _rider.combo._moves, "and counts (%s)" % _rider.combo._moves)
	_check(_game.body.ride.side() == -before, "now the other foot is in front")
	var most := 0.0
	var last := node.global_basis.orthonormalized()
	for i in 60:
		await get_tree().process_frame
		var now := node.global_basis.orthonormalized()
		most = maxf(most, last.get_rotation_quaternion().angle_to(now.get_rotation_quaternion()))
		last = now
	_check(most < 0.35, "the board never jumps round (%.2f)" % most)


func test_grabs_have_names() -> void:
	for gear in Gear.all():
		_jump_from(gear.id, 14.0)
		for i in 2:
			Input.action_press("trick")
			await _wait(0.35)
			_check(_rider.grabbing, "%s: the trick button grabs" % gear.id)
			Input.action_release("trick")
			await _wait(0.1)
		await _until_landed()
		var moves: Dictionary = _rider.combo._moves
		_check(gear.grabs[0] in moves, "%s in %s" % [gear.grabs[0], moves.keys()])
		_check(gear.grabs[1] in moves, "and %s with the next press" % gear.grabs[1])


func test_grab_and_turn_together() -> void:
	_jump_from("snowboard", 14.0)
	await _wait(0.1)
	Input.action_press("tuck")
	await _wait(0.05)
	Input.action_press("trick")
	Input.action_press("move_right")
	await _wait(0.6)
	_check(_rider.grabbing and absf(_rider.spin) > 3.0, "turning with a hand on the board")
	_let_go()
	await _until_landed()
	var names := " ".join(_rider.combo._moves.keys())
	_check("Backside" in names or "Switch" in names, "both count: %s" % names)
	_check("Indy" in names, "the grab as well")


func test_slides_down_like_a_leaf() -> void:
	_take("snowboard")
	var at := _steep_place()
	var form := _land.round_at(at.x, at.y)
	var down := -Vector2(form.y, form.z).normalized()
	print("  a slope of %d degrees" % rad_to_deg(atan(Vector2(form.y, form.z).length())))
	_put(at, at + down * 10.0, 0.5)
	var aside := Vector2(-down.y, down.x)
	var start := _rider.position
	var far := Vector2.ZERO
	for k in 2:
		for i in 24:
			form = _land.round_at(_rider.position.x, _rider.position.z)
			var across := Vector2(form.z, -form.y).normalized()
			_steer_to(_flat() + across * (30.0 if k == 0 else -30.0))
			await _wait(0.1)
			_check_leaf(i)
		var off := _flat() - Vector2(start.x, start.z)
		if k == 0:
			far = off
	var back := _flat() - Vector2(start.x, start.z)
	_check(far.dot(aside) > 2.0, "slides to one side (%.1f m)" % far.dot(aside))
	_check(back.dot(aside) < far.dot(aside) - 2.0, "and back without turning round")
	_check(_rider.position.y < start.y - 1.0, "and down (%.1f m)" % (start.y - _rider.position.y))


func _steep_place() -> Vector2:
	var best := Vector2.ZERO
	var most := 0.0
	for title: String in Land.places.runs:
		for point: Array in Land.places.runs[title]:
			var form := _land.round_at(point[0], point[2])
			var rise := Vector2(form.y, form.z).length()
			if rise > most and rise < 0.7:
				most = rise
				best = Vector2(point[0], point[2])
	return best


func _check_leaf(i: int) -> void:
	if i == 12:
		_check(_rider.skiing.is_leafing, "on one edge")
		_check(_rider.speed() < 6.0, "slowly (%.1f m/s)" % _rider.speed())


func test_presses_and_rests() -> void:
	_take("snowboard")
	var spot := _on_run("Long Ribbon", 0.3)
	_put(spot[0], spot[1], 14.0)
	Input.action_press("trick")
	for i in 14:
		_steer_to(_flat() + (spot[1] - spot[0]).normalized() * 30.0)
		await _wait(0.1)
	_check("Tail Press" in _rider.combo._moves, "the trick button lifts the nose")
	_put(spot[0], spot[1])
	_rider.state = Rider.State.SKI
	await _wait(4.5)
	var hips := _game.body.figure.hips.origin.y
	_check(hips < 0.35, "whoever waits sits down in the snow (%.2f m)" % hips)
	for i in 10:
		_steer_to(_flat() + (spot[1] - spot[0]).normalized() * 30.0)
		await _wait(0.1)
	_check(_rider.speed() > 1.5, "and is off again at once (%.1f)" % _rider.speed())


# --- Taking it along -----------------------------------------------------------------------------


func test_every_state_shows_it() -> void:
	for gear in Gear.all():
		if gear.kind == Gear.Kind.SKIS:
			continue
		_take(gear.id)
		var node := _game.body.ride.node
		_put(Vector2(-40, 800), Vector2(-60, 900))
		Input.action_press("move_up")
		await _wait(1.5)
		_check(node.is_visible_in_tree(), "%s comes along on foot" % gear.id)
		var away := node.global_position.distance_to(_rider.position)
		_check(away < 3.4, "close by (%.1f m)" % away)
		_check(_game.body.figure.skis == Figure.Skis.HIDDEN, "and no skis")
		_put(Vector2(60, -300), Vector2(140, 100), 12.0, 50.0)
		await _tap("jump")
		await _wait(1.0)
		_check(_rider.state == Rider.State.GLIDE and node.visible, "it flies along")
		var spot := _on_run("Moonlight", 0.4)
		_put(spot[0], spot[1], 14.0)
		await _wait(0.4)
		_rider._fall_over(_rider.velocity)
		await _wait(0.6)
		away = node.global_position.distance_to(_rider.position)
		_check(away < 8.0, "does not get lost in a fall (%.1f m)" % away)
		await _wait(1.6)
		away = node.global_position.distance_to(_rider.visible_position)
		_check(_rider.state == Rider.State.SKI and away < 1.0, "and is there afterwards")


func test_lifts_take_it_along() -> void:
	var lift := _game.lifts[1]
	for gear in Gear.all():
		lift.release()
		_take(gear.id)
		_rider.place(lift.stations[0].on_deck(10.8, 0.0), 0.0)
		await _wait(0.2)
		_game.hud.ride_wanted.emit(true)
		var seconds := 0.0
		while _rider.state != Rider.State.RIDE and seconds < 40.0:
			await _wait(0.25)
			seconds += 0.25
		_check(_rider.state == Rider.State.RIDE, "%s gets on (%.0f s)" % [gear.id, seconds])
		await _wait(3.0)
		var node := _game.body.ride.node
		if gear.kind != Gear.Kind.SKIS:
			var away := node.global_position.distance_to(_rider.visible_position)
			_check(away < 2.5, "and it comes along (%.1f m)" % away)


func test_marks_and_powder() -> void:
	var marks: SnowMarks = _game.get_node("SnowMarks")
	var spot := _on_run("Moonlight", 0.4)
	for id: String in ["snowboard", "sledge"]:
		_take(id)
		_put(spot[0], spot[1], 12.0)
		await _wait(0.8)
		_check(not marks._last[0].is_empty(), "%s leaves a line" % id)
		_check(marks._last[1].is_empty() == (id == "snowboard"), "one for each runner")


func test_choice_is_kept() -> void:
	_take("surfer")
	Journey.settings.goofy = true
	Journey.save()
	Journey.settings.gear = "skis"
	_check(Journey.load_save(), "the save file loads")
	_check(Journey.settings.gear == "surfer" and Journey.settings.goofy, "with what you ride")
	Journey.settings.gear = "no such thing"
	_game.apply_settings()
	_check(_rider.gear.id == "skis", "something unknown means skis")


# --- Choosing ------------------------------------------------------------------------------------


func _press_at(at: Vector2, by_finger: bool) -> void:
	for is_down: bool in [true, false]:
		var event: InputEvent
		if by_finger:
			var touch := InputEventScreenTouch.new()
			touch.position = at
			touch.pressed = is_down
			event = touch
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = at
			click.pressed = is_down
			event = click
		Input.parse_input_event(event.xformed_by(get_viewport().get_final_transform()))
		await _wait(0.05)


func test_choose_at_a_rack() -> void:
	var screen := _game.gear_screen
	var cards := screen.picker._cards
	var rack := _land.racks[0].origin
	_put(Vector2(rack.x + 1.2, rack.z), Vector2(rack.x, rack.z))
	await _wait(0.3)
	_check(screen.is_at_rack(_rider), "a rack is close")
	await _tap("interact")
	_check(screen.visible and get_tree().paused, "the choice opens and time stops")
	_check(cards[0].has_focus(), "the skis are chosen")
	await _tap("ui_right")
	_check(cards[1].has_focus(), "a key or a pad moves on")
	await _tap("ui_accept")
	_check(_rider.gear.id == "snowboard", "and takes the snowboard")
	await _tap("ui_accept")
	_check(Journey.settings.gear_look == 1, "once more is the next design")
	await _press_at(cards[2].get_global_rect().get_center(), false)
	_check(_rider.gear.id == "surfer", "the mouse takes the powder surfer")
	await _press_at(cards[3].get_global_rect().get_center(), true)
	_check(_rider.gear.id == "sledge", "a finger takes the sledge")
	await _tap("pause")
	_check(not screen.visible and not get_tree().paused, "and on it goes")
	_put(Vector2(rack.x + 9.0, rack.z), Vector2(rack.x, rack.z))
	await _wait(0.1)
	_check(not screen.is_at_rack(_rider), "nothing to choose further away")


func test_choose_in_the_menu() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	_game.menu.open()
	_game.menu._open_gear()
	var picker: GearPicker = _game.menu._sheet.find_children("*", "GearPicker", true, false)[0]
	_check(picker.is_visible_in_tree(), "the menu has the choice too")
	picker._cards[1].pressed.emit()
	_check(_rider.gear.id == "snowboard", "and it counts at once")
	_game.menu._sheet.close()
	_check(_game.menu.visible and get_tree().paused, "and back to the menu")
	_game.menu.close()
	_check(not get_tree().paused, "and out")


func test_choose_fits_the_screen() -> void:
	var window := get_window()
	var before := window.content_scale_size
	_game.gear_screen.open()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1560, 720), Vector2i(720, 1280)]:
		window.content_scale_size = size
		await _wait(0.1)
		var screen := get_viewport().get_visible_rect()
		var all := _game.gear_screen.picker.get_parent() as Control
		_check(
			screen.encloses(all.get_global_rect()), "fits %s: %s" % [size, all.get_global_rect()]
		)
	window.content_scale_size = before
	_game.gear_screen.close()


# --- Others --------------------------------------------------------------------------------------


func test_others_ride_them_too() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	var boards := 0
	var sledges := 0
	for skier in crowd._skiers:
		if skier is Skater:
			continue
		boards += int(skier.moves == Skier.ON_BOARD)
		sledges += int(skier is Sledger)
	var all := crowd._skiers.filter(func(s: Skier) -> bool: return s is not Skater).size()
	print("  %d on the runs: %d boards, %d sledges" % [all, boards, sledges])
	_check(absf(boards / float(all) - 0.33) < 0.06, "a third rides a snowboard")
	_check(sledges > 5 and sledges < all / 6, "and a few a sledge")


func test_others_spin_when_bumped() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	for skier in crowd._skiers:
		if skier is Sledger:
			skier.act = Skier.Act.SKI
			_check(not skier.hit(Vector3.RIGHT, 9.0), "a sledger stays on")
			var turned := 0.0
			var last := skier.place.basis.orthonormalized()
			for i in 80:
				skier.move(1.0 / FPS, _land, _rider)
				var now := skier.place.basis.orthonormalized()
				turned += last.z.angle_to(now.z)
				last = now
			_check(turned > 5.0 and turned < 8.0, "but goes round once (%.1f)" % turned)
			return
