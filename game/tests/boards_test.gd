extends Playing


func test_debug() -> void:
	Journey.settings.gear = "snowboard"
	_game.apply_settings()
	var spot := _on_run("Long Ribbon", 0.3)
	_put(spot[0], spot[1], 15.0)
	Input.action_press("move_up")
	for i in 5:
		await _wait(0.3)
		var b := _game.body
		print(_rider.position, " body ", b.global_position, " frame ", b._frame.transform)
		print(b.figure.hips, b.ride.lies, b.figure.feet[0], b._roll, " ", b._skid, " ", b._whirled)
		print(b.figure.bones[0])
