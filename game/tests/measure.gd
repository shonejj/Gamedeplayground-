extends Node
## Puts numbers on how the game feels, to compare before and after a change. Not a test:
##   godot --headless --fixed-fps 60 --path game res://tests/measure.tscn -- load
##   ... -- smooth        how much the rider shakes on the screen while skiing, gliding and riding
##   ... -- cost          what each part costs per picture
##   ... -- spikes        which part of the game makes single pictures late
##   ... -- stuck 0 4     places nobody can leave; part 0 of 4, so four can run side by side
## With --fixed-fps 144 or 40 it shows what a fast screen or a slow phone sees.

const SCREEN := Vector2(1280, 720)
const REACH := 1890.0  # how far from the middle of the world places are tried out

var _game: Mountain
var _rider: Rider


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Journey.save_path = "user://measure_%d.json" % OS.get_process_id()
	var start := Time.get_ticks_msec()
	var scene: PackedScene = load("res://mountain/mountain.tscn")
	var loaded := Time.get_ticks_msec()
	_game = scene.instantiate()
	var parts := {}
	if args[0] == "load":
		for child in _game.get_children():
			child.tree_entered.connect(func() -> void: parts["entered"] = Time.get_ticks_usec())
			child.ready.connect(func() -> void: parts[String(child.name)] = Time.get_ticks_usec())
	var began := Time.get_ticks_usec()
	add_child(_game)
	var ready_at := Time.get_ticks_msec()
	_rider = _game.rider
	_game.get_node("Quality").set_process(false)
	_game.menu._on_go()
	for hint: String in ["walk", "ski", "tuck", "trick", "wing", "fold", "ride", "whirl"]:
		Journey.learned[hint] = true
	_game.camera.closeness = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	_game.camera.closeness = 1.0
	if args[0] == "load":
		print("load scene %d ms, build it %d ms" % [loaded - start, ready_at - loaded])
		for id: String in parts:
			if parts[id] - began > 4000:
				print("%6d ms  %s" % [(parts[id] - began) / 1000, id])
			began = parts[id]
	else:
		await call("_" + args[0], args.slice(1))
	DirAccess.remove_absolute(Journey.save_path)
	get_tree().quit()


func _smooth(args: PackedStringArray) -> void:
	var wanted := args[0] if args.size() > 0 else ""
	for title: String in Land.places.runs:
		var line: Array = Land.places.runs[title]
		if line[0][1] - line[-1][1] < 40.0 or wanted not in title:
			continue
		_put(_flat(line[2]), _flat(line[4]), 8.0)
		await _watch("ski " + title, 30.0, _follow_run.bind(line))
	if wanted == "skate" or wanted == "":
		_to_the_ice()
		await _watch("skate", 25.0, _figures)
	if wanted != "" and wanted != "other":
		return
	_put(_spot("highdeck", 20.0, 5.0), _spot("highdeck", 20.0, 335.0), 14.0)
	_rider.position.y += 40.0
	_rider.cut()
	_rider.state = Rider.State.AIR
	_rider._open_wing()
	await _watch("glide", 20.0, _weave)
	var lift: Lift = _game.lifts[0]
	_rider.place(lift._stop_spots[0] + lift._side * 14.0, 0.0)
	lift.ask(_rider, true)
	await _watch("ride", 25.0, func(_t: float) -> void: pass)


## The clock runs for real and every picture takes a different time, as on a busy phone. Prints how
## far the rider is drawn from where it should be at that moment, in centimetres.
func _uneven(_args: PackedStringArray) -> void:
	var line: Array = Land.places.runs["Long Ribbon"]
	_put(_flat(line[2]), _flat(line[4]), 8.0)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var times := PackedFloat64Array()
	var spots := PackedVector3Array()
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < 20_000_000:
		_follow_run(0.0, line)
		OS.delay_usec(random.randi_range(6000, 30000))
		await get_tree().process_frame
		times.append((Time.get_ticks_usec() - start) / 1e6)
		await get_tree().process_frame
		times[-1] = (Time.get_ticks_usec() - start) / 1e6
		spots.append(_rider.visible_position)
	var off := PackedFloat32Array()
	for i in range(60, spots.size() - 3):
		# A straight line through two pictures before and two after.
		var t0 := (times[i - 2] + times[i - 1]) / 2.0
		var t1 := (times[i + 1] + times[i + 2]) / 2.0
		var a := (spots[i - 2] + spots[i - 1]) / 2.0
		var b := (spots[i + 1] + spots[i + 2]) / 2.0
		off.append(spots[i].distance_to(a.lerp(b, (times[i] - t0) / (t1 - t0))))
	print("uneven pictures: %d, off by %s cm" % [spots.size(), _spread(off, 0.01)])


func _to_the_ice() -> void:
	var rink := (_game.land as Land).ovals[0].middle
	_put(Vector2(rink.x + 20.0, rink.z), Vector2(rink.x, rink.z), 6.0)


## Round and round on the rink, to the left and to the right.
func _figures(t: float) -> void:
	var land: Land = _game.land
	var turn := 0.9 if fmod(t, 12.0) < 6.0 else -0.9
	var way := _rider.forward().rotated(Vector3.UP, turn)
	if land.ovals[0].outside(_rider.position) > -5.0:
		way = _rider.position.direction_to(land.ovals[0].middle)
	_steer(_rider.position + way * 30.0)


func _weave(t: float) -> void:
	var turn := sin(t * 0.7)
	_steer(_rider.position + _rider.forward().rotated(Vector3.UP, turn) * 30.0)


func _follow_run(_t: float, line: Array) -> void:
	var here := Vector2(_rider.position.x, _rider.position.z)
	var best := 0
	for i in line.size():
		if here.distance_squared_to(_flat(line[i])) < here.distance_squared_to(_flat(line[best])):
			best = i
	var goal := _flat(line[mini(best + 2, line.size() - 1)])
	_steer(Vector3(goal.x, 0.0, goal.y))


## Follows the rider for a while. Shake is what is left of its path on the screen, in pixels of a
## 1280 x 720 picture, when the smooth movement is taken away.
func _watch(what: String, seconds: float, pilot: Callable) -> void:
	var spots := PackedVector2Array()
	var views := PackedVector3Array()
	var turns := PackedFloat32Array()
	var hops := 0
	var crashes := [0]
	var count := func() -> void: crashes[0] += 1
	_rider.bumped.connect(count)
	var small_hops := 0
	var air := 0.0
	var before := _rider.state
	var far := 0.0
	var last := _rider.position
	var step := get_process_delta_time()
	var t := -1.2
	while t < seconds:
		pilot.call(t)
		await get_tree().process_frame
		t += step
		if t < 0.0:
			continue  # the camera is still on its way to where the rider was put
		var view := _game.camera.global_transform.affine_inverse()
		var p := view * _rider.visible_position
		var size := SCREEN.y / 2.0 / tan(deg_to_rad(_game.camera.fov / 2.0))
		spots.append(Vector2(p.x, -p.y) / maxf(-p.z, 1.0) * size)
		views.append(-_game.camera.global_transform.basis.z)
		turns.append(_game.body._frame.global_basis.get_euler().y)
		far += Vector2(_rider.position.x - last.x, _rider.position.z - last.z).length()
		last = _rider.position
		if _rider.state == Rider.State.AIR:
			air += step
		elif before == Rider.State.AIR:
			hops += 1
			small_hops += int(air < 0.3)
			air = 0.0
		before = _rider.state
	_rider.bumped.disconnect(count)
	var window := maxi(2, int(0.07 / step))
	var shake := PackedFloat32Array()
	var sway := PackedFloat32Array()
	var twist := PackedFloat32Array()
	for i in range(window, spots.size() - window):
		var middle := Vector2.ZERO
		var facing := Vector3.ZERO
		for k in range(-window, window + 1):
			middle += spots[i + k]
			facing += views[i + k]
		shake.append(spots[i].distance_to(middle / (window * 2 + 1)))
		sway.append(rad_to_deg(views[i].angle_to(facing)) * SCREEN.y / _game.camera.fov)
		twist.append(
			absf(wrapf(turns[i + 1] - turns[i], -PI, PI) - wrapf(turns[i] - turns[i - 1], -PI, PI))
		)
	print(
		(
			"%-20s %5.0f m  %.0f km/h  hops %d (tiny %d)  bumps %d  shake %s px  view %s px  twist %s"
			% [
				what,
				far,
				far / seconds * 3.6,
				hops,
				small_hops,
				crashes[0],
				_spread(shake),
				_spread(sway),
				_spread(twist, 0.01)
			]
		)
	)


func _spread(values: PackedFloat32Array, unit := 1.0) -> String:
	var sorted := values.duplicate()
	sorted.sort()
	return (
		"%.2f/%.2f/%.1f"
		% [
			sorted[sorted.size() / 2] / unit,
			sorted[int(sorted.size() * 0.95)] / unit,
			sorted[-1] / unit
		]
	)


## Skis down a run with every part of the game called by hand, one after the other, and timed.
## Prints for each part what a picture costs normally, in 1 of 100 pictures and at worst, in
## microseconds.
func _spikes(args: PackedStringArray) -> void:
	var on_ice := args.size() > 0 and args[0] == "skate"
	var line: Array = Land.places.runs[args[0] if args.size() > 0 and not on_ice else "Long Ribbon"]
	_put(_flat(line[2]), _flat(line[4]), 8.0)
	if on_ice:
		_to_the_ice()
	var parts: Array[Callable] = []
	_collect(_game, parts)
	var took := {}
	var all := PackedFloat32Array()
	for i in 1500:
		if on_ice:
			_figures(i / 60.0)
		else:
			_follow_run(0.0, line)
		var picture := 0.0
		for part in parts:
			var start := Time.get_ticks_usec()
			part.call(1.0 / 60.0)
			var each := float(Time.get_ticks_usec() - start)
			picture += each
			if i > 60:
				var id := "%s %s" % [part.get_object().name, part.get_method()]
				var list: PackedFloat32Array = took.get(id, PackedFloat32Array())
				list.append(each)
				took[id] = list
		if i > 60:
			all.append(picture)
		if i % 50 == 0:
			await get_tree().process_frame
	took["ALL TOGETHER"] = all
	for id: String in took:
		var sorted: PackedFloat32Array = took[id].duplicate()
		sorted.sort()
		if sorted[-1] > 400.0:
			print(
				(
					"%-34s %6.0f  1%% %6.0f  worst %6.0f"
					% [id, sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[-1]]
				)
			)


## Takes over calling a node and everything below it.
func _collect(node: Node, parts: Array[Callable]) -> void:
	for method: String in ["_physics_process", "_process"]:
		if node.has_method(method) and node.get_script():
			parts.append(Callable(node, method))
	if node != _game:
		node.set_process(false)
		node.set_physics_process(false)
	else:
		node.set_process(false)
	for child in node.get_children():
		_collect(child, parts)


func _cost(_args: PackedStringArray) -> void:
	var line: Array = Land.places.runs["Long Ribbon"]
	_put(_flat(line[2]), _flat(line[4]), 8.0)
	for i in 60:
		_follow_run(0.0, line)
		await get_tree().process_frame
	_cost_of(_game, "")


func _cost_of(node: Node, _path: String) -> void:
	for method: String in ["_process", "_physics_process"]:
		if node.has_method(method) and node != self:
			var count := 40
			var start := Time.get_ticks_usec()
			for i in count:
				node.call(method, 1.0 / 60.0)
			var each := (Time.get_ticks_usec() - start) / float(count)
			if each > 15.0:
				print("%8.0f us  %s %s" % [each, node.name, method])
	for child in node.get_children():
		_cost_of(child, "")


## From many places all over the mountain: can you get away on foot or on skis in any direction?
func _stuck(args: PackedStringArray) -> void:
	var part := int(args[0]) if args.size() > 0 else 0
	var parts := int(args[1]) if args.size() > 1 else 1
	var gap := float(args[2]) if args.size() > 2 else 90.0
	_game.process_mode = Node.PROCESS_MODE_DISABLED
	var side := int(2.0 * REACH / gap)
	var bad := 0
	var all := 0
	for i in side * side:
		if i % parts != part:
			continue
		var at := Vector2(i % side, floori(float(i) / side)) * gap - Vector2.ONE * REACH
		var best := 0.0
		var uphill := 0.0
		for d in 8:
			var way := Vector2.from_angle(d * TAU / 8.0)
			_rider.place(Vector3(at.x, 2000.0, at.y), 0.0)
			_rider.position.y = _game.land.height_at(at.x, at.y)
			var from := _rider.position
			for k in 300:
				_steer(from + Vector3(way.x, 0.0, way.y) * 400.0)
				_rider._physics_process(1.0 / 60.0)
			var away := Vector2(_rider.position.x - at.x, _rider.position.z - at.y).length()
			best = maxf(best, away)
			uphill += float(away < 12.0)
		all += 1
		if best < 20.0 or uphill >= 6.0:
			bad += 1
			print("STUCK %d %d  best %.0f m, %d of 8 ways blocked" % [at.x, at.y, best, uphill])
	print("%d of %d places are hard to leave" % [bad, all])


## A place on the map: so many metres east and south of the middle of a building place.
func _spot(pad: String, east: float, south: float) -> Vector2:
	var at := Land.beside(pad, east, south)
	return Vector2(at.x, at.z)


func _flat(p: Array) -> Vector2:
	return Vector2(p[0], p[2])


func _put(at: Vector2, toward: Vector2, speed: float) -> void:
	var way := (toward - at).normalized()
	_rider.place(Vector3(at.x, 2000.0, at.y), atan2(-way.x, -way.y))
	_rider.position.y = _game.land.height_at(at.x, at.y)
	_rider.cut()
	_rider.velocity = Vector3(way.x, 0.0, way.y) * speed
	_rider.state = Rider.State.SKI
	_game.camera.snap()


func _steer(goal: Vector3) -> void:
	var way := (goal - _rider.position) * Vector3(1, 0, 1)
	var stick := way.normalized().rotated(Vector3.UP, -_rider.view_yaw)
	if _rider.state == Rider.State.GLIDE:
		# A wing is flown: left and right lean it, whatever way the camera looks.
		var off := wrapf(atan2(-way.x, -way.z) - _rider.heading, -PI, PI)
		stick = Vector3(clampf(-off * 1.5, -1.0, 1.0), 0.0, 0.0)
	for pair: Array in [
		["move_right", stick.x],
		["move_left", -stick.x],
		["move_down", stick.z],
		["move_up", -stick.z]
	]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
