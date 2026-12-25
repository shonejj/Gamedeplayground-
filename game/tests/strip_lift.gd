extends "res://tests/strip.gd"
## Getting into a car and out of it, picture by picture.


func _ask(which: int, stop: int, up: bool) -> Lift:
	var lift := _game.lifts[which]
	_rider.place(lift.stations[stop].on_deck(9.0, 0.0), 0.0)
	_game.camera.snap()
	_game.hud.ride_wanted.emit(up)
	return lift


func _until(step: Passenger.Step) -> void:
	for i in 1200:
		if _rider.passenger.step == step:
			return
		await get_tree().physics_frame


func _cabin_in() -> void:
	_ask(0, 0, true)
	await _until(Passenger.Step.GET_IN)
	await _eight("cabin_in", 2.5, 6.0, 1.2, 0.28)


func _chair_in() -> void:
	_ask(1, 0, true)
	await _until(Passenger.Step.GET_IN)
	await _eight("chair_in", 3.6, 6.5, 1.8, 0.3)


func _chair_ride() -> void:
	_ask(1, 0, true)
	await _until(Passenger.Step.RIDE)
	await _wait(6.0)
	await _eight("chair_ride", 3.8, 6.0, 1.0, 0.4)


func _cabin_ride() -> void:
	_ask(0, 0, true)
	await _until(Passenger.Step.RIDE)
	await _wait(3.0)
	await _eight("cabin_ride", 2.0, 9.0, 2.0, 0.8)


func _chair_out() -> void:
	_ask(1, 0, true)
	await _until(Passenger.Step.RIDE)
	Input.action_press("tuck")
	await _until(Passenger.Step.GET_OUT)
	await _eight("chair_out", 0.8, 6.5, 1.8, 0.3)


func _round_the_wheel() -> void:
	_ask(0, 2, false)
	await _until(Passenger.Step.RIDE)
	await _eight("round_the_wheel", 2.4, 16.0, 7.0, 0.7)
