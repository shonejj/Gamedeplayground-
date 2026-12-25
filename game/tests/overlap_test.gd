extends Playing
## Nothing in the world stands inside something else, hangs in the air or blocks a way, and nobody
## can walk or fly into a building. For the list with places run tools/world/check_world.py.


func _enter_tree() -> void:
	Kit.is_noting = true


func test_overlaps() -> void:
	var placed := Placed.new(_game)
	var since := Time.get_ticks_msec()
	var found := placed.look()
	for line in found:
		print("  ", line)
	print("  %d things looked at in %d ms" % [placed.count(), Time.get_ticks_msec() - since])
	_check(placed.count() > 1000, "everything was found (%d)" % placed.count())
	_check(found.is_empty(), "%d things are in each other's way" % found.size())


## Running against houses and stations from all sides, nobody ends up inside.
func test_nobody_walks_into_buildings() -> void:
	var boxes := _game.land.solids.boxes.filter(
		func(box: Solids.Box) -> bool: return box.id in ["house", "platform", "lodge", "cafe"]
	)
	_check(boxes.size() > 20, "there are buildings (%d)" % boxes.size())
	var inside := 0
	for i in boxes.size():
		var box: Solids.Box = boxes[i]
		var a := i * 2.4
		var out := Vector3(cos(a), 0.0, sin(a)) * (box.half.length() + 3.0)
		var spot := Vector3(box.middle.x, 0.0, box.middle.y) + out
		spot.y = _land.height_at(spot.x, spot.z)
		_rider.place(spot, atan2(out.x, out.z))
		_game.camera.yaw = atan2(out.x, out.z)
		Input.action_press("move_up")
		Input.action_press("tuck")
		for k in 60 * 4:
			await get_tree().physics_frame
			var p := box.inside(_rider.position).abs()
			var deep := minf(box.half.x - p.x, box.half.y - p.y)
			if deep > 0.05 and _rider.position.y < box.top - 0.3:
				inside += 1
				print("  inside %s at %s, %.1f m" % [box.id, _rider.position, deep])
				break
		_let_go()
	_check(inside == 0, "%d times somebody got into a building" % inside)


## Who comes down on a roof slides off it and stands in the snow.
func test_roofs_are_slippery() -> void:
	for house: Dictionary in Land.places.houses.slice(0, 6):
		var above := Land.vec(house.p) + Vector3(1.5, 13.0, 0.6)
		_rider.place(above, 0.0)
		_rider.state = Rider.State.AIR
		await _wait(6.0)
		var is_out := _land.solids.is_free(_rider.position, 0.2)
		_check(
			is_out and _rider.height < 0.5,
			"off the roof at %s, %s" % [_rider.position, _rider.height]
		)
