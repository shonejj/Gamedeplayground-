extends Playing
## Is the great mountain whole? Buildings on level ground, bridges that end on the rim, no gap where
## the scenery begins, and a view that always shows the rider. Run with tools/check.sh.


func test_land_is_huge() -> void:
	var top := 0.0
	var low := 9999.0
	for flag: Dictionary in Land.places.flags:
		top = maxf(top, flag.p[1])
		low = minf(low, flag.p[1])
	_check(top - low > 1800.0, "the summit stands far above the valley (%.0f m)" % (top - low))


func test_land_is_level_where_people_built() -> void:
	for lift: Dictionary in Land.places.lifts:
		for stop: String in lift.stops:
			var pad: Array = Land.places.pads[stop]
			var worst := 0.0
			for k in 32:
				var way := (
					Vector2.from_angle(k * TAU / 16.0) * float(pad[3]) * (0.5 if k < 16 else 0.95)
				)
				var ground := _land.height_at(pad[0] + way.x, pad[2] + way.y)
				worst = maxf(worst, absf(ground - pad[1]))
			_check(worst < 0.8, "%s stands on level ground (%.1f m off)" % [stop, worst])
	for house: Dictionary in Land.places.houses:
		var at := Land.vec(house.p)
		for corner in 4:
			var way := Vector3(3.6, 0.0, 0.0).rotated(
				Vector3.UP, deg_to_rad(house.turn) + PI / 4.0 + corner * PI / 2.0
			)
			var out := at + way * float(house.size)
			var off := _land.height_at(out.x, out.z) - at.y
			_check(off > -1.6 and off < 1.2, "the house at %s stands well (%.1f m)" % [at, off])


func test_land_carries_the_bridges() -> void:
	for bridge: Dictionary in Land.places.bridges:
		for end: Array in [bridge.a, bridge.b]:
			var off := Land.vec(end).y - _land.height_at(end[0], end[2])
			_check(absf(off) < 0.8, "the bridge at %s ends on the rim (%.1f m)" % [end, off])


## The scenery is drawn from its own, coarser heights. At the border both must agree.
func test_land_meets_the_scenery() -> void:
	var far := Land.read_floats("far_height.bin", Land.FAR_COUNT * Land.FAR_COUNT)
	var worst := 0.0
	var step := Land.FAR_CELL
	for k in range(-60, 61):
		for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var at := side * step * 63.0 + side.orthogonal() * step * k
			var i := roundi((at.x + Land.FAR_HALF) / step)
			var j := roundi((at.y + Land.FAR_HALF) / step)
			var gap := absf(far[j * Land.FAR_COUNT + i] - _land.height_at(at.x, at.y))
			worst = maxf(worst, gap)
	_check(worst < 12.0, "the land goes on without a step at the border (%.1f m)" % worst)


func test_view_shows_the_rider_everywhere() -> void:
	var camera := _game.camera
	var hidden := PackedStringArray()
	for flag: Dictionary in Land.places.flags:
		_put_at_flag(flag)
		for way in 6:
			camera.turn_to(way * TAU / 6.0)
			await _wait(2.0)
			var here := camera.position
			var above := here.y - _land.height_at(here.x, here.z)
			_check(above > 1.0, "%s: the view stays out of the ground (%.1f m)" % [flag.id, above])
			var head := _rider.position + Vector3.UP * 1.5
			for t in 20:
				var p := head.lerp(here, (t + 1) / 21.0)
				if _land.height_at(p.x, p.z) > p.y + 0.3:
					hidden.append("%s %d" % [flag.id, way])
					break
	_check(hidden.size() <= 2, "the rider can be seen from all sides (%s)" % ", ".join(hidden))


## Whoever stands and looks for a while sees more of the land.
func test_view_opens_when_you_rest() -> void:
	_put(_spot("lakeside", 6.0, 30.0), _spot("lakeside", 100.0, 0.0))
	await _wait(1.5)
	var camera := _game.camera
	var near := camera.position.distance_to(_rider.position)
	await _wait(12.0)
	var far := camera.position.distance_to(_rider.position)
	_check(far > near * 1.25, "the view opens after a while (%.0f to %.0f m)" % [near, far])
	_steer_to(_spot("lakeside", 100.0, 0.0))
	await _wait(3.0)
	var again := camera.position.distance_to(_rider.position)
	_check(again < far * 0.85, "and comes back when you go on (%.0f m)" % again)
