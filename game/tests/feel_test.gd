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
	for stop in lift._stops.size():
		var middle := lift._stop_spots[stop] - lift._side * 6.0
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
				"%s: aboard (at %s)" % [here, _rider.position - lift._stop_spots[stop]]
			)
			longest = maxf(longest, seconds)
			if _rider.state == Rider.State.RIDE:
				_rider.hop_off()
	print("  %s: aboard after %.0f s at most" % [lift.plan.name, longest])


# --- Fingers -------------------------------------------------------------------------------------


func test_touch_stick_appears_under_the_thumb() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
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
	_put(Vector2(-60, 770), Vector2(-60, 700))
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
	_put(Vector2(0, -600), Vector2(0, -400), 14.0, 60.0)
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
	var lift := _game.lifts[0]
	_put(Vector2(lift._stop_spots[0].x, lift._stop_spots[0].z), Vector2.ZERO)
	await _finger(0, Vector2(300, 420), true)
	await _wait(0.2)
	var button := _game.hud.get("_up") as Button
	_check(button.is_visible_in_tree(), "the button is there")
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
