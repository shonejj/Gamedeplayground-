extends Playing
## Walking and climbing: feet that do not slide, hands that touch the rock, and a body that never
## jumps from one pose to another. Run with tools/check.sh.


## Everything that is measured while the player does something.
class Watch:
	var slid := 0.0  # the furthest a standing boot moved while it stood, in metres
	var off_ground := 0.0  # the furthest a standing boot was above or below the ground
	var off_wall := 0.0  # the same for hands and toes on a wall
	var held := 0  # moments with at least three limbs on the wall
	var least := 4  # limbs on the wall at the same time
	var on_wall := 0  # moments
	var turned := 0.0  # the quickest turn of a bone, in radians per moment
	var turned_bone := ""
	var moved := 0.0  # the furthest a bone jumped against the hips in one moment, in metres
	var jerk := 0.0  # of the hips: how much their speed changes in one moment
	var faced := 1.0  # how squarely the body looked at the wall, at worst
	var is_sound := true  # no broken numbers
	var modes := {}


func _watch(seconds: float) -> Watch:
	var seen := Watch.new()
	var body := _game.body
	var gait := body.gait
	var ascent := _rider.afoot.ascent
	var before: Array[Transform3D] = []
	var hips: Array[Vector3] = []
	for k in roundi(seconds * FPS):
		if ascent.mode == Ascent.Mode.WALL:
			_game.camera.yaw = _rider.heading
		await get_tree().process_frame
		var place := body._frame.global_transform
		var bones := body.figure.bones
		seen.modes[ascent.mode] = true
		for bone in bones:
			seen.is_sound = seen.is_sound and bone.is_finite()
		for i in Figure.COUNT:
			var part := i - (Figure.LEFT if i < Figure.RIGHT else Figure.RIGHT)
			if before.is_empty() or (i >= Figure.LEFT and part >= Figure.SKI):
				continue
			var turn := before[i].basis.get_rotation_quaternion().angle_to(
				bones[i].basis.get_rotation_quaternion()
			)
			if turn > seen.turned:
				seen.turned = turn
				seen.turned_bone = Figure.names()[i]
			var gone := (bones[i].origin - bones[0].origin) - (before[i].origin - before[0].origin)
			seen.moved = maxf(seen.moved, gone.length())
		before = bones.duplicate()
		hips.append(place * bones[0].origin)
		if hips.size() > 3:
			var n := hips.size()
			var push := hips[n - 1] - hips[n - 2] * 2.0 + hips[n - 3]
			var push_before := hips[n - 2] - hips[n - 3] * 2.0 + hips[n - 4]
			seen.jerk = maxf(seen.jerk, push.distance_to(push_before))
		if ascent.mode == Ascent.Mode.WALL:
			_watch_wall(seen, gait.climbing, place)
			continue
		for i in 2:
			var foot := gait._feet[i]
			if not foot.is_down or ascent.mode != Ascent.Mode.NONE or body._fade > 0.0:
				continue
			var sole := place * body.figure.sole(i)
			var pivot := Stride.HEEL if foot.pitch > 0.0 else Stride.BALL
			var at := sole * pivot
			var flat := at - foot.stands * (pivot * RiderBody.SIZE)
			seen.slid = maxf(seen.slid, Vector2(flat.x, flat.z).length())
			var floor_y := _land.floor_at(at + Vector3.UP * 0.5)
			seen.off_ground = maxf(seen.off_ground, absf(at.y - floor_y))
	return seen


func _watch_wall(seen: Watch, climbing: Climbing, place: Transform3D) -> void:
	seen.on_wall += 1
	var ascent := climbing.ascent
	seen.faced = minf(seen.faced, (-place.basis.z.normalized()).dot(ascent.into))
	if _game.body._fade > 0.0 or ascent.leap > 0.0:
		return
	var holds := 0
	for k in 4:
		var limb := climbing._limbs[k]
		if not limb.holds():
			continue
		holds += 1
		if climbing._still > Climbing.REST_AFTER:
			continue
		var figure := climbing.figure
		var at := Vector3.ZERO
		if k >= 2:
			at = place * (figure.sole(k - 2) * Climbing.TOE)
		else:
			var s := Figure.LEFT if k == 0 else Figure.RIGHT
			at = figure.bones[s + Figure.HAND].origin + figure.fist(k)
			at = place * (at + Climbing.AXE if climbing._icy > 0.5 else at)
		var off := at.distance_to(limb.at)
		seen.off_wall = maxf(seen.off_wall, off)
	seen.least = mini(seen.least, holds)
	seen.held += int(holds >= 3)


# --- On the ground -------------------------------------------------------------------------------


func test_steps_do_not_slide() -> void:
	for how: Array in [[0.55, 0.0, "strolling"], [1.0, 0.3, "jogging"], [1.0, 3.0, "running"]]:
		var at := Vector2(-40, 800)
		_put(at, at + Vector2(30, 60))
		Input.action_press("move_up", how[0])
		await _wait(0.6 + how[1])
		var seen := await _watch(1.6)
		print("  %s at %.1f m/s: %s" % [how[2], _rider.speed(), _tell(seen)])
		_check(seen.slid < 0.03, "%s, boots stay where they are (%.3f m)" % [how[2], seen.slid])
		_check(seen.off_ground < 0.13, "on the ground (%.2f m)" % seen.off_ground)
		_check(seen.turned < 0.45, "no bone snaps (%.2f, %s)" % [seen.turned, seen.turned_bone])
		_check(seen.is_sound, "no broken numbers")


func test_steps_start_stop_and_turn() -> void:
	_put(Vector2(-40, 800), Vector2(-10, 860))
	var presses := [["move_up"], [], ["move_right"], ["move_left"], [], ["move_down"], []]
	var worst := Watch.new()
	for keys: Array in presses:
		_let_go()
		for key: String in keys:
			Input.action_press(key)
		var seen := await _watch(0.7)
		worst.slid = maxf(worst.slid, seen.slid)
		worst.turned = maxf(worst.turned, seen.turned)
		worst.moved = maxf(worst.moved, seen.moved)
		_check(seen.is_sound, "no broken numbers")
	print("  ", _tell(worst))
	_check(worst.slid < 0.12, "boots hardly slide in sharp turns (%.3f m)" % worst.slid)
	_check(worst.turned < 0.6, "no bone snaps (%.2f)" % worst.turned)
	_let_go()
	await _wait(1.0)
	var feet := _game.body.gait._feet
	var apart: float = feet[0].stands.origin.distance_to(feet[1].stands.origin)
	_check(feet[0].is_down and feet[1].is_down, "in the end both feet stand")
	_check(apart < 0.5, "side by side (%.2f m)" % apart)


func test_steps_idle_ends_at_once() -> void:
	_put(Vector2(-40, 800), Vector2(-10, 860))
	await _wait(0.5)
	var idling := _game.body.gait.idling
	for habit: String in Idling.HABITS:
		idling.begin(habit)
		idling.habit = habit
		var seen := await _watch(Idling.HABITS[habit] * 0.5)
		_check(seen.turned < 0.45, "%s is one soft movement (%.2f)" % [habit, seen.turned])
		Input.action_press("move_up")
		seen = await _watch(0.35)
		_check(seen.turned < 0.6, "%s: off without a jerk (%.2f)" % [habit, seen.turned])
		_check(idling.habit == "" or idling._much < 0.05, "%s ends when you go" % habit)
		_let_go()
		await _wait(0.4)


# --- On a wall -----------------------------------------------------------------------------------


func test_wall_rock_and_ice() -> void:
	for how: Array in [[66.0, 86.0, true, "rock"], [54.0, 70.0, false, "snow and ice"]]:
		for skip in 2:
			_climb_at(steep(_land, how[0], how[1], how[2], 14.0, skip))
			Input.action_press("move_up")
			await _watch(1.0)
			var from := _rider.position.y
			var seen := await _watch(4.0)
			print("  %s: up %.1f m, %s" % [how[3], _rider.position.y - from, _tell(seen)])
			_check(seen.on_wall > 100, "%s: on the wall" % how[3])
			_check(_rider.position.y - from > 3.0, "and up it")
			_check(seen.faced > 0.8, "always facing it (%.2f)" % seen.faced)
			_check(seen.off_wall < 0.14, "hands and toes hold it (%.2f m)" % seen.off_wall)
			_check(seen.least >= 2, "never less than two holds (%d)" % seen.least)
			_check(seen.held > seen.on_wall * 0.5, "mostly three (%d)" % seen.held)
			_check(seen.is_sound, "no broken numbers")
			_let_go()


func test_wall_sideways_and_down() -> void:
	_climb_at(steep(_land, 66.0, 86.0, true, 30.0))
	Input.action_press("move_up")
	await _watch(3.0)
	for key: String in ["move_left", "move_right", "move_down"]:
		_let_go()
		Input.action_press(key)
		await _watch(0.4)
		var from := _rider.position
		var seen := await _watch(1.6)
		var gone := _rider.position - from
		print("  %s: %s, %s" % [key, gone.snappedf(0.1), _tell(seen)])
		_check(seen.on_wall > 80, "%s: still on the wall" % key)
		_check(gone.length() > 1.4, "%s moves along it (%.1f m)" % [key, gone.length()])
		_check(seen.faced > 0.8, "with the face to it (%.2f)" % seen.faced)
		_check(seen.off_wall < 0.16, "holding on (%.2f m)" % seen.off_wall)
	_let_go()
	var there := _rider.position
	await _wait(2.5)
	_check(there.distance_to(_rider.position) < 0.8, "let go of the stick and you rest there")
	_check(_rider.climbing, "hanging on")


func test_wall_jumps() -> void:
	_climb_at(steep(_land, 68.0, 86.0, true, 30.0))
	Input.action_press("move_up")
	await _watch(5.0)
	var from := _rider.position.y
	await _tap("jump")
	var seen := await _watch(0.7)
	_check(_rider.climbing, "a leap ends on the wall again")
	_check(_rider.position.y - from > 1.8, "higher up (%.1f m)" % (_rider.position.y - from))
	_check(seen.turned < 0.9, "without a jerk (%.2f)" % seen.turned)
	_let_go()
	await _wait(0.6)
	var into := _rider.afoot.ascent.into
	Input.action_press("jump")
	await _wait(0.25)
	_check(_rider.state == Rider.State.AIR, "without the stick it goes away from the wall")
	_check(_rider.velocity.dot(into) < -3.0, "out into the air")
	_check(_rider.forward().dot(into) < -0.8, "turned round already")
	await _wait(0.5)
	_check(_rider.state == Rider.State.GLIDE, "and holding on opens the wing")


func test_wall_over_the_top() -> void:
	var tops := 0
	var worst := 0.0
	var tried := 0
	for skip in 5:
		_climb_at(steep(_land, 62.0, 86.0, true, 5.0, skip))
		var seconds := 0.0
		var got_up := false
		Input.action_press("move_up")
		while seconds < 45.0 and not got_up:
			var seen := await _watch(0.5)
			worst = maxf(worst, seen.turned)
			seconds += 0.5
			got_up = Ascent.Mode.TOP in seen.modes
		tried += 1
		if got_up:
			await _wait(1.6)
			tops += int(_rider.position.y > 0.0)
		_let_go()
	print("  %d of %d walls climbed to the top, quickest turn %.2f" % [tops, tried, worst])
	_check(tops >= 3, "most walls end at an edge that can be climbed over (%d)" % tops)
	_check(worst < 1.0, "no pose jumps (%.2f)" % worst)


func _tell(seen: Watch) -> String:
	return (
		(
			"slid %.3f, off ground %.2f, off wall %.2f, three holds %d of %d (least %d), turn %.2f %s,"
			% [
				seen.slid,
				seen.off_ground,
				seen.off_wall,
				seen.held,
				seen.on_wall,
				seen.least,
				seen.turned,
				seen.turned_bone
			]
		)
		+ " jump %.2f, jerk %.3f" % [seen.moved, seen.jerk]
	)


## A place that is so steep, in degrees, and of rock or not, and goes on like that for some way up.
static func steep(
	land: Land, from: float, to: float, wants_rock: bool, high := 16.0, skip := 0
) -> Vector3:
	var pick := RandomNumberGenerator.new()
	pick.seed = 11
	var reach := Land.HALF * 0.78
	for k in 90000:
		var x := pick.randf_range(-reach, reach)
		var z := pick.randf_range(-reach, reach)
		var at := Vector3(x, 0.0, z)
		var fits := true
		var climbed := 0.0
		while fits and climbed < high:
			var form := land.round_at(at.x, at.z)
			var rise := Vector2(form.y, form.z)
			var angle := rad_to_deg(atan(rise.length()))
			var rock := land.cover_at(at.x, at.z).r
			fits = angle > from and angle < to and (rock > 0.6 if wants_rock else rock < 0.3)
			fits = fits and land.deck_at(Vector3(at.x, form.x, at.z)) == null
			var up := rise.normalized() / maxf(rise.length(), 0.1)
			at += Vector3(up.x, 0.0, up.y)
			climbed += 1.0
		if fits:
			skip -= 1
			if skip < 0:
				return Vector3(x, land.height_at(x, z), z)
	print("  no place like that")
	return Vector3.ZERO


func _climb_at(spot: Vector3) -> void:
	var form := _land.round_at(spot.x, spot.z)
	_put(Vector2(spot.x, spot.z), Vector2(spot.x + form.y, spot.z + form.z))
