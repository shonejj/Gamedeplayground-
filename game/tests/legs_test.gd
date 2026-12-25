extends Playing
## Walking and climbing: feet that do not slide, hands that touch the rock, and a body that never
## jumps from one pose to another. Run with tools/check.sh.

## Everything that is measured while the player does something.

const FLAT := Vector2(-304, 1376)  # sixty level metres to the east of it


class Watch:
	var slid := 0.0  # the furthest a standing boot moved while it stood, in metres
	var off_ground := 0.0  # the furthest a standing boot was above or below the ground
	var off_wall := 0.0  # the same for hands and toes on a wall
	var off_limb := ""
	var held := 0  # moments with at least three limbs on the wall
	var least := 4  # limbs on the wall at the same time
	var on_wall := 0  # moments
	var turned := 0.0  # the quickest turn of a bone, in radians per moment
	var turned_bone := ""
	var moved := 0.0  # the furthest a bone jumped against the hips in one moment, in metres
	var jerk := 0.0  # of the hips: how much their speed changes in one moment
	var faced := 1.0  # how squarely the body looked at the wall, at worst
	var is_sound := true  # no broken numbers
	var path := ""  # what it was doing: ground, wall or top, and how steep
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
		if k % 20 == 0:
			seen.path += (
				" %s%.0f"
				% [
					"GWT"[ascent.mode] if _rider.state == Rider.State.WALK else "A",
					rad_to_deg(ascent.angle)
				]
			)
		for bone in bones:
			seen.is_sound = seen.is_sound and bone.is_finite()
		if _rider.state != Rider.State.WALK:
			before.clear()  # flying and skiing are looked at in other tests
			continue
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
		if ascent.mode != Ascent.Mode.NONE or _rider.state != Rider.State.WALK:
			continue
		for i in 2:
			var foot := gait._feet[i]
			if not foot.is_down or body._fade > 0.0:
				continue
			var sole := place * body.figure.sole(i)
			var pivot := Stride.HEEL if foot.pitch > 0.0 else Stride.BALL
			var at := sole * pivot
			var flat := at - foot.stands * (pivot * RiderBody.SIZE)
			seen.slid = maxf(seen.slid, Vector2(flat.x, flat.z).length())
			var floor_y := _rider.afoot.floor_under(at)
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
		var changes := climbing._icy > 0.05 and climbing._icy < 0.95  # taking the axes out or away
		if climbing._still > Climbing.REST_AFTER or changes:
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
		if off > seen.off_wall:
			seen.off_wall = off
			seen.off_limb = ["left hand", "right hand", "left foot", "right foot"][k]
	seen.least = mini(seen.least, holds)
	seen.held += int(holds >= 3)


# --- On the ground -------------------------------------------------------------------------------


func test_steps_do_not_slide() -> void:
	for how: Array in [[0.55, 0.0, "strolling"], [1.0, 0.3, "jogging"], [1.0, 3.0, "running"]]:
		_put(FLAT, FLAT + Vector2(60, 0))
		Input.action_press("move_up", how[0])
		await _wait(0.6 + how[1])
		var seen := await _watch(1.6)
		print("  %s at %.1f m/s: %s" % [how[2], _rider.speed(), _tell(seen)])
		_check(seen.slid < 0.03, "%s, boots stay where they are (%.3f m)" % [how[2], seen.slid])
		_check(seen.off_ground < 0.13, "on the ground (%.2f m)" % seen.off_ground)
		_check(seen.turned < 0.62, "no bone snaps (%.2f, %s)" % [seen.turned, seen.turned_bone])
		_check(seen.is_sound, "no broken numbers")


func test_steps_start_stop_and_turn() -> void:
	_put(FLAT, FLAT + Vector2(60, 0))
	await _wait(0.5)
	var presses := [["move_up"], [], ["move_right"], ["move_left"], [], ["move_down"], []]
	var worst := Watch.new()
	for keys: Array in presses:
		_let_go()
		for key: String in keys:
			Input.action_press(key)
		var seen := await _watch(0.7)
		worst.slid = maxf(worst.slid, seen.slid)
		if seen.turned > worst.turned:
			worst.turned = seen.turned
			worst.turned_bone = "%s %s" % [seen.turned_bone, keys]
		worst.moved = maxf(worst.moved, seen.moved)
		_check(seen.is_sound, "no broken numbers")
	print("  ", _tell(worst))
	_check(worst.slid < 0.12, "boots hardly slide in sharp turns (%.3f m)" % worst.slid)
	_check(worst.turned < 0.6, "no bone snaps (%.2f, %s)" % [worst.turned, worst.turned_bone])
	_let_go()
	await _wait(1.0)
	var feet := _game.body.gait._feet
	var apart: float = feet[0].stands.origin.distance_to(feet[1].stands.origin)
	_check(feet[0].is_down and feet[1].is_down, "in the end both feet stand")
	_check(apart < 0.5, "side by side (%.2f m)" % apart)


func test_steps_idle_ends_at_once() -> void:
	_put(FLAT, FLAT + Vector2(60, 0))
	await _wait(0.5)
	var idling := _game.body.gait.idling
	for habit: String in Idling.HABITS:
		idling.begin(habit)
		idling.habit = habit
		var seen := await _watch(Idling.HABITS[habit] * 0.5)
		_check(seen.turned < 0.45, "%s is soft (%.2f %s)" % [habit, seen.turned, seen.turned_bone])
		Input.action_press("move_up")
		seen = await _watch(0.35)
		_check(
			seen.turned < 0.6, "%s: off softly (%.2f %s)" % [habit, seen.turned, seen.turned_bone]
		)
		_check(idling.habit == "" or idling._much < 0.05, "%s ends when you go" % habit)
		_let_go()
		await _wait(0.4)


# --- On a wall -----------------------------------------------------------------------------------


func test_wall_rock_and_ice() -> void:
	for how: Array in [[true, "rock"], [false, "snow and ice"]]:
		for skip in 2:
			if how[0]:
				hang(_game, wall(_land, 20.0, skip))
			else:
				_climb_at(steep(_land, 54.0, 70.0, false, 14.0, skip))
			Input.action_press("move_up")
			await _watch(1.0)
			var from := _rider.position.y
			var seen := await _watch(4.0)
			print("  %s: up %.1f m, %s" % [how[1], _rider.position.y - from, _tell(seen)])
			_check(seen.on_wall > 100, "%s: on the wall" % how[1])
			_check(_rider.position.y - from > 3.0, "and up it")
			_check(seen.faced > 0.8, "always facing it (%.2f)" % seen.faced)
			_check(seen.off_wall < 0.14, "hands and toes hold it (%.2f m)" % seen.off_wall)
			_check(seen.least >= 2, "never less than two holds (%d)" % seen.least)
			_check(seen.turned < 0.9, "no bone snaps (%.2f)" % seen.turned)
			_check(seen.held > seen.on_wall * 0.5, "mostly three (%d)" % seen.held)
			_check(seen.is_sound, "no broken numbers")
			_let_go()


func test_wall_sideways_and_down() -> void:
	hang(_game, wall(_land, 24.0))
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
		_check(seen.turned < 1.1, "no bone snaps (%.2f, %s)" % [seen.turned, seen.turned_bone])
		_check(seen.off_wall < 0.16, "holding on (%.2f m)" % seen.off_wall)
	_let_go()
	var there := _rider.position
	await _wait(2.5)
	_check(there.distance_to(_rider.position) < 0.8, "let go of the stick and you rest there")
	_check(_rider.climbing, "hanging on")


func test_wall_jumps() -> void:
	hang(_game, wall(_land, 24.0))
	Input.action_press("move_up")
	await _watch(2.5)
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
	var bone := ""
	var tried := 0
	for skip in 5:
		_climb_at(_under_an_edge(skip))
		await _wait(0.1)  # being put there is a jump, that does not count
		var seconds := 0.0
		var got_up := false
		Input.action_press("move_up")
		while seconds < 45.0 and not got_up:
			var seen := await _watch(0.5)
			if seen.turned > worst:
				worst = seen.turned
				bone = seen.turned_bone + seen.path
			seconds += 0.5
			got_up = Ascent.Mode.TOP in seen.modes
		tried += 1
		if got_up:
			await _wait(1.6)
			tops += int(_rider.position.y > 0.0)
		_let_go()
	print("  %d of %d walls climbed to the top, quickest turn %.2f" % [tops, tried, worst])
	_check(tops >= 3, "most walls end at an edge that can be climbed over (%d)" % tops)
	_check(worst < 1.0, "no pose jumps (%.2f, %s)" % [worst, bone])


func _tell(seen: Watch) -> String:
	return (
		(
			"slid %.3f, off ground %.2f, off wall %.2f %s, three holds %d of %d (least %d), turn %.2f %s,"
			% [
				seen.slid,
				seen.off_ground,
				seen.off_wall,
				seen.off_limb,
				seen.held,
				seen.on_wall,
				seen.least,
				seen.turned,
				seen.turned_bone
			]
		)
		+ " jump %.2f, jerk %.3f %s" % [seen.moved, seen.jerk, seen.path]
	)


## A steep place from which it is not far to where the wall ends.
func _under_an_edge(skip: int) -> Vector3:
	for k in 60:
		var spot := steep(_land, 62.0, 86.0, true, 5.0, k)
		var at := spot
		var up := 0.0
		var lies := 0.0  # metres of flatter ground in a row
		while up < 30.0 and lies < 4.0:
			var form := _land.round_at(at.x, at.z)
			var rise := Vector2(form.y, form.z)
			lies = lies + 1.0 if rise.length() < Ascent.EDGE * 0.8 else 0.0
			var way := rise.normalized() / maxf(rise.length(), 1.0)
			at += Vector3(way.x, 0.0, way.y)
			up += 1.0
		if lies >= 4.0:
			skip -= 1
			if skip < 0:
				return spot
	print("  no edge like that")
	return Vector3.ZERO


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


## A cliff as it is drawn, upright for so many metres: a place at its foot, and the way into it.
static func wall(land: Land, high := 20.0, skip := 0) -> Array[Vector3]:
	var pick := RandomNumberGenerator.new()
	pick.seed = 5
	var reach := Land.HALF * 0.78
	for k in 60000:
		var x := pick.randf_range(-reach, reach)
		var z := pick.randf_range(-reach, reach)
		var form := land.round_at(x, z)
		var rise := Vector2(form.y, form.z)
		if rise.length() < 1.8 or land.cover_at(x, z).r < 0.6:
			continue
		var into := Vector3(rise.x, 0.0, rise.y).normalized()
		var foot := Vector3.INF
		var fits := true
		var deep := 0.0
		var up := 0.0
		while fits and up < high:
			var from := Vector3(x, form.x + 3.0 + up, z) - into * 10.0
			var far := Holds.meet(land, from, into, 24.0)
			var leans := absf(far - deep) if foot != Vector3.INF else 0.0
			fits = far < INF and Holds.is_cliff and leans < 1.5
			fits = fits and Holds.facing.y < 0.55 and Holds.facing.dot(into) < -0.7
			if foot == Vector3.INF:
				foot = from + into * (far - 0.4)
			deep = far
			up += 1.5
		if fits:
			skip -= 1
			if skip < 0:
				return [foot, into]
	print("  no wall like that")
	return [Vector3.ZERO, Vector3.FORWARD]


## Put the player on that wall.
static func hang(game: Mountain, place: Array[Vector3]) -> void:
	var rider := game.rider
	var at := place[0]
	rider.place(at, atan2(-place[1].x, -place[1].z))
	rider.position = at
	if not rider.afoot.ascent.grab(place[1], 3.0):
		print("  nothing to hold on to")
	rider.cut()
	game.camera.snap()


func _climb_at(spot: Vector3) -> void:
	var form := _land.round_at(spot.x, spot.z)
	_put(Vector2(spot.x, spot.z), Vector2(spot.x + form.y, spot.z + form.z))
