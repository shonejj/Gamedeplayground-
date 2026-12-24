# gdlint: disable=max-public-methods
extends Node
## Plays Powderwing with simulated button presses and checks that everything works.
## Run with tools/check.sh. Names after "--" choose which tests to run.

const FPS := 60
const MOVES: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var _failed := 0
var _checks := 0
var _game: Mountain
var _rider: Rider
var _land: Land


func _ready() -> void:
	seed(1)
	var wanted := OS.get_cmdline_user_args()
	Journey.save_path = "user://test_journey_%d.json" % OS.get_process_id()
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_rider = _game.rider
	_land = _game.land
	_check(_game.menu.visible and not _rider.is_physics_processing(), "opens on the title screen")
	_game.menu._on_go()
	for method: Dictionary in get_method_list():
		var test: String = method["name"]
		if not test.begins_with("test_"):
			continue
		if (
			wanted.is_empty()
			or Array(wanted).any(func(part: String) -> bool: return part != "" and part in test)
		):
			_reset()
			await call(test)
	DirAccess.remove_absolute(Journey.save_path)
	_check(_checks > 1, "at least one test ran")
	print("PLAY_TEST %s: %d checks, %d failed" % ["FAIL" if _failed else "OK", _checks, _failed])
	get_tree().quit(1 if _failed else 0)


# --- The world -----------------------------------------------------------------------------------


func test_world_places_are_sound() -> void:
	_check(_land.height_at(-170, -640) > 850.0, "the summit is high up")
	_check(_land.height_at(-600, 500) < 120.0, "the lake lies in the valley")
	_check(Land.places.flags.size() == 12, "there are twelve flags")
	for flag: Dictionary in Land.places.flags:
		var at := Land.vec(flag.p)
		_check(
			absf(_land.height_at(at.x, at.z) - at.y) < 1.5, "%s stands on the ground" % flag.name
		)
		_check(_land.normal_at(at.x, at.z, 3.0).y > 0.8, "%s is on fairly level ground" % flag.name)
	for house: Dictionary in Land.places.houses:
		for flag: Dictionary in Land.places.flags:
			_check(
				Land.vec(house.p).distance_to(Land.vec(flag.p)) > 9.0,
				"%s is clear of houses" % flag.name
			)


func test_world_edge_turns_back() -> void:
	_put(Vector2(900, 700), Vector2(1100, 700), 20.0)
	for i in 20:
		_steer_to(Vector2(2000, 700))
		await _wait(0.5)
	_check(_rider.position.x < 990.0, "nobody leaves the map (%.0f)" % _rider.position.x)


# --- Moving --------------------------------------------------------------------------------------


func test_walk_follows_the_view() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	var start := _rider.position
	Input.action_press("move_right")
	await _wait(0.6)
	var moved := (_rider.position - start) * Vector3(1, 0, 1)
	_check(moved.length() > 1.8, "walks off at once (%.1f m)" % moved.length())
	_check(
		moved.normalized().dot(_game.camera.global_basis.x) > 0.95,
		"right on the stick is right on screen"
	)
	_check(_rider.state == Rider.State.WALK, "level ground is walked")


func test_walk_downhill_starts_skiing() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1])
	for i in 12:
		_steer_to(_flat() + (spot[1] - spot[0]))
		await _wait(0.25)
	_check(_rider.state == Rider.State.SKI, "skis run by themselves downhill")
	_check(_rider.speed() > 8.0, "gathers speed (%.1f m/s)" % _rider.speed())


func test_skis_hold_on_a_slope() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1])
	_rider.state = Rider.State.SKI
	var start := _rider.position
	await _wait(1.5)
	_check(_rider.position.distance_to(start) < 3.0, "you can stand still on a slope")


func test_climb_to_the_summit() -> void:
	_put(Vector2(-100, -400), Vector2(-170, -640))
	var goal := Vector2(-170, -637)
	var seconds := 0.0
	while seconds < 240.0 and _flat().distance_to(goal) > 6.0:
		_steer_to(goal)
		await _wait(0.25)
		seconds += 0.25
	_check(_flat().distance_to(goal) <= 6.0, "the summit can be climbed on foot")
	print("  climbed from Highdeck to the summit in %.0f s" % seconds)
	_check("crown" in Journey.flags, "its flag goes up")


func test_bridge_carries_you() -> void:
	var i := 0
	for bridge: Dictionary in Land.places.bridges:
		var a := Land.vec(bridge.a)
		var b := Land.vec(bridge.b)
		var back := (a - b).normalized() * 3.0
		_put(Vector2(a.x + back.x, a.z + back.z), Vector2(b.x, b.z))
		var low := INF
		for step in 160:
			_steer_to(Vector2(b.x, b.z))
			await _wait(0.25)
			low = minf(low, _rider.position.y)
			if _flat().distance_to(Vector2(b.x, b.z)) < 4.0:
				break
		_check(_flat().distance_to(Vector2(b.x, b.z)) < 4.0, "bridge %d can be crossed" % i)
		_check(low > minf(a.y, b.y) - 9.0, "bridge %d does not drop you" % i)
		i += 1


func test_trees_stop_you_gently() -> void:
	var rows := Land.read_rows("trees.bin")
	var tree := Vector2.ZERO
	for i in range(0, rows.size(), 6):
		var is_inside := maxf(absf(rows[i]), absf(rows[i + 2])) < 900.0
		if is_inside and _land.normal_at(rows[i], rows[i + 2] + 5.0, 6.0).y > 0.985:
			tree = Vector2(rows[i], rows[i + 2])
			break
	_put(tree + Vector2(0, 2.0), tree, 9.0)
	var hits := [0]
	var count := func() -> void: hits[0] += 1
	_rider.bumped.connect(count)
	for i in 6:
		_steer_to(tree)
		await _wait(0.25)
	_rider.bumped.disconnect(count)
	_check(hits[0] > 0, "running into a tree is a bump")
	_check(_flat().distance_to(tree) > 0.4, "and you do not end up inside it")
	_put(tree + Vector2(0.3, 14), tree, 11.0)
	hits[0] = 0
	_rider.bumped.connect(count)
	Input.action_press("move_up")
	await _wait(1.6)
	_rider.bumped.disconnect(count)
	_check(hits[0] == 0, "skis turn aside a little for a tree straight ahead")


func _test_run(title: String, slowest: float) -> void:
	var line: Array = Land.places.runs[title]
	_put(Vector2(line[0][0], line[0][2]), Vector2(line[3][0], line[3][2]))
	var k := 0
	var seconds := 0.0
	var fastest := 0.0
	var stuck := 0.0
	var bumps := [0]
	var count := func() -> void: bumps[0] += 1
	_rider.bumped.connect(count)
	while k < line.size() - 3 and seconds < 260.0:
		# Aim a little ahead of the nearest point, like someone reading the run.
		var nearest := k
		for i in range(maxi(k - 2, 0), mini(k + 8, line.size())):
			if _flat().distance_to(_point(line[i])) < _flat().distance_to(_point(line[nearest])):
				nearest = i
		k = maxi(k, nearest)
		_steer_to(_point(line[mini(k + 2, line.size() - 1)]))
		await _wait(0.1)
		seconds += 0.1
		fastest = maxf(fastest, _rider.speed())
		stuck += 0.1 if _rider.speed() < 1.5 else 0.0
	_rider.bumped.disconnect(count)
	var length := (line.size() - 1) * 12.0
	print(
		(
			"  %s: %d m in %.0f s, %.1f m/s on average, %.1f at most, stuck %.0f s, %d bumps"
			% [title, length, seconds, length / seconds, fastest, stuck, bumps[0]]
		)
	)
	_check(k >= line.size() - 3, "%s can be skied to the end" % title)
	_check(stuck < 6.0, "%s keeps moving" % title)
	_check(length / seconds > slowest, "%s flows" % title)
	_check(fastest < 40.0, "%s stays under control" % title)


func test_run_long_ribbon() -> void:
	await _test_run("Long Ribbon", 9.0)


func test_run_flag_run() -> void:
	await _test_run("Flag Run", 8.0)


func test_run_moonlight() -> void:
	await _test_run("Moonlight", 9.0)


func test_run_sisters_way() -> void:
	await _test_run("Sister's Way", 9.0)


# --- Flying --------------------------------------------------------------------------------------


func test_wing_opens_only_when_wanted() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	_check(not _rider.can_open_wing(), "no wing on the ground")
	await _tap("jump")
	await _wait(0.2)
	_check(_rider.state == Rider.State.AIR, "the first press only jumps")
	_put(Vector2(60, -300), Vector2(140, 100), 12.0, 50.0)
	await _wait(1.0)
	_check(
		_rider.state == Rider.State.AIR and not _game.body.wing.visible,
		"it stays packed until asked for"
	)
	await _tap("jump")
	await _wait(0.8)
	_check(
		_rider.state == Rider.State.GLIDE and _game.body.wing.visible,
		"pressing jump in the air opens it"
	)
	_check(_rider.velocity.y > -5.0, "the fall turns into a glide (%.1f m/s)" % _rider.velocity.y)
	await _tap("jump")
	await _wait(0.6)
	_check(
		_rider.state == Rider.State.AIR and not _game.body.wing.visible,
		"and pressing it again folds it"
	)


func test_wing_crosses_the_mountain() -> void:
	var goal := Vector2(-60, 782)
	_put(Vector2(60, -290), goal, 14.0, 10.0)
	await _tap("jump")
	var seconds := 0.0
	while (
		seconds < 150.0 and _rider.state == Rider.State.GLIDE and _flat().distance_to(goal) > 25.0
	):
		_steer_to(goal)
		await _wait(0.25)
		seconds += 0.25
	print("  glided from Highdeck to the village in %.0f s, %.0f m up" % [seconds, _rider.height])
	_check(_flat().distance_to(goal) <= 25.0, "you can fly from Highdeck to the village")


func test_wing_updraft_lifts() -> void:
	var draft: Array = Land.places.updrafts[0]
	_put(Vector2(draft[0], draft[2] - 20), Vector2(draft[0], draft[2]), 12.0, 40.0)
	await _tap("jump")
	var start := _rider.position.y
	for i in 32:
		_steer_to(Vector2(draft[0], draft[2]) + Vector2(16, 0).rotated(i * 0.4))
		await _wait(0.25)
	_check(
		_rider.position.y > start + 15.0,
		"warm air carries you up (%.0f m)" % (_rider.position.y - start)
	)


func test_wing_lands_softly() -> void:
	_put(Vector2(-420, 380), Vector2(-600, 500), 12.0, 14.0)
	await _tap("jump")
	for i in 240:
		if _rider.state != Rider.State.GLIDE:
			break
		await _wait(0.25)
	print("  landed as %s, %.1f m up" % [Rider.State.keys()[_rider.state], _rider.height])
	_check(
		_rider.state == Rider.State.SKI or _rider.state == Rider.State.WALK,
		"gliding down ends on your feet"
	)
	_check(absf(_rider.position.y - _land.floor_at(_rider.position)) < 0.3, "on the ground")


# --- Lifts ---------------------------------------------------------------------------------------


func test_lift_gondola_carries_to_the_top() -> void:
	var lift := _game.lifts[0]
	await _ride(lift, 0, true)
	_check(_rider.state == Rider.State.RIDE, "a cabin picks you up")
	var seconds := await _until_off(150.0)
	print("  gondola: %.0f s to the top" % seconds)
	_check(lift.stop_at(_rider.position) == 2, "it ends at Highdeck")
	_check(_rider.state == Rider.State.WALK, "and you step out")
	await _ride(lift, 2, false)
	_check(_rider.state == Rider.State.RIDE, "it also takes you down")
	Input.action_press("tuck")
	await _until_off(150.0)
	_check(lift.stop_at(_rider.position) == 0, "to the bottom")


func test_lift_hop_off_and_fly() -> void:
	await _ride(_game.lifts[0], 0, true)
	while _rider.state == Rider.State.RIDE and _rider.height < 20.0:
		await _wait(0.25)
	await _tap("jump")
	await _wait(0.2)
	_check(_rider.state == Rider.State.AIR, "you can jump out of a cabin")
	await _tap("jump")
	await _wait(0.3)
	_check(_rider.state == Rider.State.GLIDE, "and open the wing")


func test_lift_hint_is_shown_once() -> void:
	var hint: Control = _game.hud._hint
	Journey.learned.erase("ride")
	await _ride(_game.lifts[0], 0, true)
	await _wait(3.0)
	_check(hint.modulate.a > 0.9, "the first ride explains the buttons")
	await _wait(8.0)
	var seen := 0.0
	for i in 80:
		await _wait(0.1)
		seen = maxf(seen, hint.modulate.a)
	_check(seen == 0.0, "then the text leaves and stays away (%.2f)" % seen)
	_check(_rider.state == Rider.State.RIDE, "all during the same ride")


func test_lift_chair_carries_to_the_top() -> void:
	var lift := _game.lifts[1]
	await _ride(lift, 0, true)
	var seconds := await _until_off(120.0)
	print("  chair: %.0f s to the top" % seconds)
	_check(lift.stop_at(_rider.position) == 1, "the chair ends at Pine Shoulder")


# --- Tricks --------------------------------------------------------------------------------------


func test_trick_chain_grows_and_pays() -> void:
	var combo := Combo.new()
	var paid := [0, 0]
	combo.banked.connect(
		func(points: int, chain: int) -> void:
			paid[0] = points
			paid[1] = chain
	)
	combo.add("Grab", 100)
	combo.add("Ring", 100)
	combo.add("Grab", 100)
	_check(combo.chain == 3, "every move adds to the chain")
	_check(combo.points == 250, "repeating a move is worth less (%d)" % combo.points)
	combo.step(Combo.HOLD + 0.1)
	_check(paid == [750, 3], "the chain pays points times length (%s)" % [paid])
	combo.add("Grab", 100)
	combo.drop()
	_check(paid == [750, 3] and combo.chain == 0, "a fall ends it without points")


func test_trick_spin_and_grab() -> void:
	_put(Vector2(60, -300), Vector2(140, 100), 14.0, 26.0)
	Input.action_press("trick")
	Input.action_press("move_right")
	await _wait(0.9)
	_check(_rider.spin > 5.0, "holding trick and a side spins (%.1f)" % _rider.spin)
	_let_go()
	for i in 40:
		if _rider.state != Rider.State.AIR:
			break
		await _wait(0.1)
	_check(_rider.combo.chain >= 1, "landing it starts a combo")
	_check("Spin" in str(_rider.combo._moves), "and names it")


func test_trick_powder_drift() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 16.0)
	Input.action_press("trick")
	for i in 12:
		_steer_to(
			(
				_flat()
				+ Vector2(-_rider.forward().z, _rider.forward().x) * 30.0
				+ (spot[1] - spot[0]) * 3.0
			)
		)
		await _wait(0.1)
	_check("Powder Drift" in _rider.combo._moves, "holding trick in a turn drifts")


# --- Flags, saving, screens ----------------------------------------------------------------------


func test_flags_all_twelve() -> void:
	var last := [""]
	var keep := func(id: String, _place: String) -> void: last[0] = id
	_game.flags.raised.connect(keep)
	for flag: Dictionary in Land.places.flags:
		_put(Vector2(flag.p[0] + 3.0, flag.p[2] + 3.0), Vector2(flag.p[0], flag.p[2]))
		await _wait(0.1)
		_check(last[0] == flag.id, "%s can be reached" % flag.name)
	_game.flags.raised.disconnect(keep)
	_check(Journey.flags.size() == 12, "all twelve count")
	_check(Journey.next_flag(_rider.position).is_empty(), "then the marker rests")


func test_flags_goal_can_be_chosen() -> void:
	Journey.flags = {}
	_check(
		Journey.next_flag(Land.vec(Land.places.flags[0].p)).id == "highdeck",
		"the nearest flag is the goal"
	)
	Journey.goal = "owl"
	_check(Journey.next_flag(Vector3.ZERO).id == "owl", "unless another is chosen on the map")
	Journey.reach("owl")
	_check(Journey.goal == "", "reaching it clears the choice")


func test_save_and_load() -> void:
	Journey.start_over()
	Journey.reach("lake")
	Journey.reach("owl")
	Journey.settings.wing = 1
	Journey.save()
	Journey.start_over()
	Journey.settings.wing = 0
	_check(Journey.load_save(), "the save file loads")
	_check(Journey.flags.size() == 2 and Journey.last_flag == "owl", "flags come back")
	_check(int(Journey.settings.wing) == 1, "settings come back")
	Journey.settings.wing = 0
	var file := FileAccess.open(Journey.save_path, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	_check(not Journey.load_save(), "a damaged file is refused, not a crash")


func test_screens_open_and_close() -> void:
	await _tap("map")
	_check(_game.map.visible and get_tree().paused, "the map opens and time stops")
	_game.map.close()
	_check(not get_tree().paused, "and closes again")
	_game.menu.open()
	_check(get_tree().paused, "the menu stops time")
	_game.menu.close()
	_check(not get_tree().paused and not _game.menu.visible, "and goes away")


func test_screens_starting_over_asks_first() -> void:
	_put(Vector2(-60, 770), Vector2(-60, 700))
	Journey.reach("village")
	Journey.reach("lake")
	_game.menu.open()
	_game.menu._on_again()
	_check(Journey.flags.size() >= 2 and _game.menu.visible, "one press only asks")
	_game.menu.close()
	_game.menu.open()
	_game.menu._on_again()
	_check(Journey.flags.size() >= 2, "it asks again after the menu was closed")
	_game.menu._on_again()
	await _wait(0.2)
	_check(not Journey.flags.has("village"), "the second press clears the flags")
	_check(_flat().distance_to(Vector2(14, -309)) < 12.0, "and puts you back on Highdeck")


func test_screens_slow_picture_keeps_sound_sane() -> void:
	var sound: Soundscape = _game.get_node("Soundscape")
	_put(Vector2(-60, 770), Vector2(-60, 700))
	sound.level.glide = 0.5
	sound._process(0.2)
	var loud: float = sound.level.glide
	_check(loud >= 0.0 and loud < 0.2, "the ski sound fades out (%.2f)" % loud)


func test_screens_quality_steps() -> void:
	var quality: Quality = _game.get_node("Quality")
	var sun: DirectionalLight3D = _game.get_node("Weather")._sun
	var before := quality.level
	Journey.settings.blur = true
	quality.level = 0
	quality.apply()
	_check(sun.shadow_enabled and quality.blur.visible, "the best level has shadows and soft edges")
	var cliff := quality.scenery._far_cliffs[0]
	var reach := cliff.visibility_range_end
	var air: Environment = _game.get_node("Weather").environment
	var renderer := RenderingServer.get_current_rendering_method()
	var is_rich := air.volumetric_fog_enabled and air.ssao_enabled
	_check(is_rich == (renderer == "forward_plus"), "and light in the air where that is possible")
	quality.level = Quality.LAST
	quality.apply()
	_check(not sun.shadow_enabled and not quality.blur.visible, "the last level has neither")
	_check(not air.volumetric_fog_enabled and not air.ssao_enabled, "nor light in the air")
	_check(cliff.visibility_range_end < reach, "nor broken stone far away")
	Journey.settings.blur = false
	quality.level = 0
	quality.apply()
	_check(not quality.blur.visible, "soft edges stay off when the player turned them off")
	quality.level = before
	quality.apply()


# --- The body -----------------------------------------------------------------------------------


## The longest and shortest a bone gets, compared with its real length.
func _bone_stretch(figure: Figure) -> Vector2:
	var out := Vector2(1.0, 1.0)
	for s: int in [Figure.LEFT, Figure.RIGHT]:
		for part: int in [Figure.ARM, Figure.FOREARM, Figure.THIGH, Figure.SHIN]:
			var real := Figure.rest[s + part].distance_to(Figure.rest[s + part + 1])
			var now := figure.bones[s + part].origin.distance_to(figure.bones[s + part + 1].origin)
			out = Vector2(minf(out.x, now / real), maxf(out.y, now / real))
	return out


func test_body_bones_keep_their_length() -> void:
	var body: RiderBody = _game.body
	var worst := Vector2(1.0, 1.0)
	_put(Vector2(-40, 800), Vector2(-60, 900))
	Input.action_press("move_up")
	for i in 60:
		await _wait(1.0 / FPS)
		var now := _bone_stretch(body.figure)
		worst = Vector2(minf(worst.x, now.x), maxf(worst.y, now.y))
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 14.0)
	await _tap("jump")
	Input.action_press("trick")
	for i in 90:
		await _wait(1.0 / FPS)
		var now := _bone_stretch(body.figure)
		worst = Vector2(minf(worst.x, now.x), maxf(worst.y, now.y))
	_check(worst.x > 0.99 and worst.y < 1.01, "arms and legs never stretch (%s)" % worst)


func test_body_walks_without_sliding() -> void:
	_put(Vector2(-40, 800), Vector2(-60, 900))
	Input.action_press("move_up")
	await _wait(0.8)
	var before: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var still := 0
	var frames := 90
	for i in frames:
		await _wait(1.0 / FPS)
		var one_stands := false
		for k in 2:
			var foot: Vector3 = _game.body._planted[k]
			one_stands = one_stands or foot.distance_to(before[k]) < 0.01
			before[k] = foot
		still += int(one_stands)
	_check(_rider.speed() > 3.0, "the rider is walking")
	_check(
		still > frames * 0.9, "a foot on the snow stays where it is (%d of %d)" % [still, frames]
	)


func test_body_knees_give_on_landing() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 12.0)
	await _wait(0.8)
	var before: float = _game.body.figure.hips.origin.y
	_game.body._on_landed(9.0)
	var lowest := before
	for i in 30:
		await _wait(1.0 / FPS)
		lowest = minf(lowest, _game.body.figure.hips.origin.y)
	_check(before - lowest > 0.08, "a landing goes into the knees (%.2f m)" % (before - lowest))


func test_body_tumbles_and_gets_up() -> void:
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 16.0)
	await _wait(0.3)
	_rider._fall_over(_rider.velocity)
	_check(_rider.state == Rider.State.FALL, "a hard crash throws you off your feet")
	await _wait(0.8)
	var body: RiderBody = _game.body
	var head := body._frame.global_transform * body.figure.bones[Figure.HEAD].origin
	var up := head.y - _land.height_at(head.x, head.z)
	_check(up > -0.4 and up < 1.1, "the body lies in the snow (head %.2f m up)" % up)
	_check(body._tumble.points[0].distance_to(_rider.position) < 3.0, "and stays close by")
	await _wait(1.2)
	_check(_rider.state == Rider.State.SKI, "then you are back on your skis")
	var stretch := _bone_stretch(body.figure)
	_check(stretch.x > 0.97 and stretch.y < 1.03, "in one piece")


func test_sound_follows_what_you_do() -> void:
	var sound: Soundscape = _game.get_node("Soundscape")
	_put(Vector2(-160, -630), Vector2(-160, -600))
	await _wait(2.0)
	_check(sound.level.wind > 0.2, "wind blows on the summit")
	_check(sound.level.glide < 0.01 and sound.level.rush < 0.01, "standing still makes no noise")
	_check(sound._loops.glide.stream_paused, "silent sounds cost nothing")
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 14.0)
	await _wait(1.0)
	_check(sound.level.glide > 0.3, "skis hiss on a groomed run (%.2f)" % sound.level.glide)
	_check(sound.level.powder < sound.level.glide, "which is not deep snow")
	_check(sound.level.scrape < 0.1, "going straight does not scrape (%.2f)" % sound.level.scrape)
	_put(Vector2(-230, -330), Vector2(-330, -260), 14.0)
	await _wait(0.7)
	_check(sound.level.powder > sound.level.glide, "deep snow sounds softer")
	_put(Vector2(70, -290), Vector2(100, -270), 15.0, 60.0)
	await _wait(0.4)
	_tap("jump")
	await _wait(0.5)
	var flaps: float = sound.level.flutter
	_check(flaps > 0.3, "the wing flaps as it opens (%.2f)" % flaps)
	await _wait(2.5)
	_check(sound.level.flutter < flaps * 0.7, "and calms down when it is full")
	_check(sound.level.glide < 0.01, "no skis in the air")


func test_physics_gate_bends_and_springs_back() -> void:
	var gates: Gates = _game.find_children("*", "Gates", true, false)[0]
	var at := gates.spots[0].translated_local(Vector3(0.55, 0.0, 0.0)).origin
	var way := Vector2(gates.spots[0].basis.z.x, gates.spots[0].basis.z.z).normalized()
	var from := Vector2(at.x, at.z) - way * 4.0
	_put(from, from + way * 10.0, 12.0)
	var most := 0.0
	for i in 60:
		await _wait(1.0 / FPS)
		most = maxf(most, gates._bend[0].at.length())
	_check(most > 0.6, "a pole you ski into goes down (%.2f rad)" % most)
	_check(most < 1.6, "but not into the snow (%.2f rad)" % most)
	_put(from + Vector2(60, 0), from + Vector2(70, 0))
	await _wait(6.0)
	_check(gates._bend[0].at.length() < 0.02, "and stands up again")
	_check(gates._awake.is_empty(), "poles at rest cost nothing")


func test_physics_bridge_gives_way() -> void:
	var bridge: Bridge = _game.find_children("*", "Bridge", true, false)[0]
	var deck := bridge.deck
	var before := deck.height(deck.centre)
	var along := Vector3.BACK.rotated(Vector3.UP, deck.yaw)
	_put(Vector2(deck.centre.x, deck.centre.z), Vector2(along.x, along.z) * 9.0)
	_game.rider.position = Vector3(deck.centre.x, before, deck.centre.z)
	_game.rider.state = Rider.State.WALK
	_game.rider.velocity = Vector3.ZERO
	await _wait(3.0)
	var dip := before - deck.height(deck.centre)
	_check(dip > 0.10 and dip < 0.8, "the bridge sinks under your weight (%.2f m)" % dip)
	var gap := absf(_game.rider.position.y - deck.height(_game.rider.position))
	_check(gap < 0.05, "you go down with it (%.2f m apart)" % gap)
	var most := 0.0
	var apart := 0.0
	for i in 40:
		await _wait(0.25)
		most = maxf(most, absf(deck.swing))
		var off := (_game.rider.position - deck.centre).rotated(Vector3.UP, -deck.yaw)
		apart = maxf(apart, absf(off.x - deck.out(off.z)))
	_check(most > 0.01 and most < 0.5, "it swings a little in the wind (%.2f m)" % most)
	_check(apart < 0.1, "and takes you along (%.2f m apart)" % apart)
	_put(Vector2(0, -300), Vector2(0, -200))
	_game.rider.position = deck.centre + Vector3(90.0, 0.0, 0.0)
	await _wait(8.0)
	dip = deck.dip[Bridge.LINKS / 2]
	_check(absf(dip) < 0.02, "and rises again when you are gone (%.3f m)" % dip)


func test_physics_cabins_swing_and_settle() -> void:
	var lift := _game.lifts[0]
	var most := 0.0
	for i in 600:
		await _wait(1.0 / FPS)
		for swing in lift._swings:
			most = maxf(most, maxf(absf(swing.at.x), absf(swing.at.z)))
	_check(most > 0.01, "cabins move in the wind and over the towers (%.3f rad)" % most)
	_check(most < 0.35, "but never swing wildly (%.3f rad)" % most)


func test_physics_snow_remembers_skis() -> void:
	var marks: SnowMarks = _game.get_node("SnowMarks")
	var spot := _on_run("Moonlight", 0.4)
	_put(spot[0], spot[1], 12.0)
	await _wait(0.5)
	_check(not marks._last[0].is_empty(), "both skis draw a line")
	_check(marks.middle.distance_to(_flat()) < 4.0, "the picture of the snow follows the rider")
	_check(marks._quads.size() < 700, "marks do not pile up")
	_tap("jump")
	await _wait(0.25)
	_check(marks._last[0].is_empty(), "no line while in the air")


func test_physics_no_mark_is_lost_on_slow_devices() -> void:
	var marks: SnowMarks = _game.get_node("SnowMarks")
	marks.set_physics_process(false)
	var at := marks.middle
	var piece := PackedVector2Array([at, at + Vector2.RIGHT, at + Vector2.ONE, at + Vector2.DOWN])
	marks._wipe.clear()
	marks._quads.clear()
	marks._inks.clear()
	marks._add(piece, 0.5, 0.5, 0.0)
	marks._painted = Vector3i(0, 1, 7)
	marks._add(piece, 0.5, 0.5, 0.0)
	marks._forget_painted(7)
	_check(marks._quads.size() == 2, "a mark stays on the list until it has been drawn")
	marks._forget_painted(8)
	_check(marks._quads.size() == 1, "then only the newer one is left")
	_check(marks._inks.size() == 1, "and its ink")
	marks.set_physics_process(true)


func test_people_ski_the_runs() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	_check(crowd._skiers.size() > 30, "there are plenty of people (%d)" % crowd._skiers.size())
	await _wait(1.0)
	for skier in crowd._skiers:
		var at := crowd._move_skier(skier, 0.0).origin
		_check(absf(at.y - _land.height_at(at.x, at.z)) < 1.6, "every skier is on the snow")


func test_people_ski_smooth_turns() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	var tightest := INF
	for skier in crowd._skiers:
		var along := 5.0
		var before := skier.line.at(along, 8.0, along * Crowd.WIGGLE, Crowd.WIGGLE)
		while along < skier.line.length - 10.0:
			along += 1.0
			var now := skier.line.at(along, 8.0, along * Crowd.WIGGLE, Crowd.WIGGLE)
			var turned := before[1].angle_to(now[1])
			tightest = minf(tightest, before[0].distance_to(now[0]) / maxf(turned, 0.0001))
			before = now
	_check(tightest > 4.0, "nobody turns tighter than skis can (%.1f m)" % tightest)


func test_only_people_in_view_are_drawn() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	await _wait(0.5)
	var camera := get_viewport().get_camera_3d()
	var seen := 0
	for idler in crowd._idlers:
		var is_near := idler.place.origin.distance_to(camera.global_position) < Throng.FAR
		seen += int(is_near and camera.is_position_in_frustum(idler.place.origin))
	var drawn := crowd._throng.shown()
	var all := drawn.x + drawn.y
	_check(seen > 0 and all >= seen, "everyone in view is drawn (%d of %d)" % [all, seen])
	_check(all < crowd.count() / 2.0, "and few others (%d of %d)" % [all, crowd.count()])
	_check(crowd._throng._groups[0].visible_instance_count == drawn.x, "no body is left over")


# --- Helpers -------------------------------------------------------------------------------------


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAILED: ", what)


func _reset() -> void:
	_let_go()
	get_tree().paused = false
	if _rider.lift:
		_rider.lift.release()
	Journey.start_over()
	_game.put_at_flag("highdeck")


func _let_go() -> void:
	for action: String in MOVES + ["jump", "trick", "tuck", "interact", "map"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * FPS)):
		await get_tree().physics_frame


func _tap(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(0.05)
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	await _wait(0.03)


func _point(p: Array) -> Vector2:
	return Vector2(p[0], p[2])


func _flat() -> Vector2:
	return Vector2(_rider.position.x, _rider.position.z)


## Push the stick towards a place on the map, whatever way the camera looks.
func _steer_to(goal: Vector2) -> void:
	var way := (goal - _flat()).normalized()
	var stick := Vector3(way.x, 0.0, way.y).rotated(Vector3.UP, -_rider.view_yaw)
	if _rider.state == Rider.State.GLIDE:
		# A wing is flown: left and right lean it, whatever way the camera looks.
		var off := wrapf(atan2(-way.x, -way.y) - _rider.heading, -PI, PI)
		stick = Vector3(clampf(-off * 1.5, -1.0, 1.0), 0.0, 0.0)
	var amounts: Array[float] = [-stick.x, stick.x, -stick.z, stick.z]
	for i in 4:
		if amounts[i] > 0.0:
			Input.action_press(MOVES[i], amounts[i])
		else:
			Input.action_release(MOVES[i])


func _put(at: Vector2, toward: Vector2, speed := 0.0, above := 0.0) -> void:
	_let_go()
	var way := (toward - at).normalized()
	_rider.place(Vector3(at.x, _land.height_at(at.x, at.y), at.y), atan2(-way.x, -way.y))
	if speed > 0.0:
		_rider.velocity = Vector3(way.x, 0.0, way.y) * speed
		_rider.state = Rider.State.SKI
	if above > 0.0:
		_rider.position.y += above
		_rider._leave_ground()
	_game.camera.snap()


func _on_run(title: String, at: float) -> Array[Vector2]:
	var line: Array = Land.places.runs[title]
	var i := int(at * (line.size() - 3))
	return [Vector2(line[i][0], line[i][2]), Vector2(line[i + 2][0], line[i + 2][2])]


func _ride(lift: Lift, stop: int, up: bool) -> void:
	_let_go()
	_rider.place(lift._stop_spots[stop], 0.0)
	await _wait(0.2)
	_check(_game.lift_here() == lift, "%s offers a ride at stop %d" % [lift.plan.name, stop])
	_game.hud.ride_wanted.emit(up)
	for i in 100:
		if _rider.state == Rider.State.RIDE:
			break
		await _wait(0.2)


func _until_off(longest: float) -> float:
	var seconds := 0.0
	while seconds < longest and _rider.state == Rider.State.RIDE:
		await _wait(0.25)
		seconds += 0.25
	await _wait(1.5)
	return seconds
