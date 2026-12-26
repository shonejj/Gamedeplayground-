extends Playing
## Weather: every mood can be set, it changes without jumps, and the lake stays free of cloud.
## Run with tools/check.sh.


func _weather() -> Weather:
	return _game.get_node("Weather")


func test_every_mood() -> void:
	var weather := _weather()
	for id: String in Mood.ORDER:
		weather.set_mood(id)
		await _wait(0.2)
		_check(weather.mood_name() == id, "%s is set" % id)
	weather.set_mood("")


## Runs the change from one mood to the next in a hurry and watches every colour.
func test_no_jumps() -> void:
	var weather := _weather()
	weather.set_mood("morning")
	weather.set_mood("")
	weather._since = Weather.STAY + Weather.CHANGE - 0.1
	var worst := 0.0
	var before := weather.mood.duplicate()
	for i in 400:
		weather._go_on(Weather.STEP)
		for part: String in weather.mood:
			if weather.mood[part] is Color:
				var a: Color = weather.mood[part]
				var b: Color = before[part]
				worst = maxf(worst, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
		before = weather.mood.duplicate()
	_check(worst < 0.02, "no colour jumps (%.4f)" % worst)


func test_places_stay_free_of_cloud() -> void:
	var weather := _weather()
	weather.set_mood("morning")
	await _wait(0.2)
	for pad: String in Land.places.pads:
		var at := Land.vec([Land.places.pads[pad][0], 0.0, Land.places.pads[pad][2]])
		at.y = Land.places.pads[pad][1] + 3.0
		_check(weather.sea.inside(at) == 0.0, "no cloud at %s" % pad)
	weather.set_mood("")
