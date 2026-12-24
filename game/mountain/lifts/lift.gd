class_name Lift
extends Node3D
## A cable car or chair lift: pylons, two moving cables and cars you can ride up or down.

const LANE := 3.4  # cables hang this far from the middle
const SPEED := 6.5
const RIDE_SPEED := 15.0
const HURRY_SPEED := 30.0
const SPACING := {"cabin": 78.0, "chair": 34.0}
const TOWERS: Array[float] = [9.0, 14.0, 20.0, 28.0, 40.0, 56.0]  # as in tools/world/make_kit.py
const POSTS: Array[float] = [9.0, 14.0, 20.0]
const HIGHEST_POST := 26.0  # beyond this the chairs need a lattice tower too
const FLOOR := {"cabin": 5.37, "chair": 5.35}  # from the cable to the passenger's feet
const FETCH_SPEED := 26.0  # while somebody waits
const WELCOME := 38.0  # metres around a station from which you can get on
const DETAIL := 240.0  # cars further away than this hang still
const GUESTS := 420.0  # and nobody sees who sits in these

@export var land: Land

var plan: Dictionary
var rider: Rider
var hurry := false

var _line := PackedVector3Array()  # one side, bottom to top, every few metres
var _length := 0.0
var _along := Vector3.ZERO
var _side := Vector3.ZERO
var _travel := 0.0
var _shown := 0.0  # as _travel, for drawing
var _speed := SPEED
var _speed_before := SPEED
var _time := 0.0
var _count := 0
var _cars: MultiMesh
var _guests: Throng
var _towers: Array[float] = []  # how far along the line each one stands
var _swings: Array[Spring] = []  # x: nose up, z: to the side
var _on_wheels := PackedByteArray()  # which cars are passing a tower
var _car := -1
var _goal := 0
var _stops: Array[float] = []
var _stop_spots: Array[Vector3] = []
var _goes_up := true
var _doors: Array[float] = []  # how far the end of each platform with the stairs is to the side
var _turn_up := Basis.IDENTITY
var _turn_down := Basis.IDENTITY


func _ready() -> void:
	var supports: Array = plan.supports
	var first := Land.vec(supports[0].p)
	var last := Land.vec(supports[-1].p)
	_along = ((last - first) * Vector3(1, 0, 1)).normalized()
	_side = _along.cross(Vector3.UP).normalized()  # right-hand side when looking uphill
	_string_cables(supports)
	_put_up_pylons(supports)
	for stop: String in plan.stops:
		var pad: Array = Land.places.pads[stop]
		var middle := Vector3(pad[0], pad[1] + 2.2, pad[2])
		_stops.append((middle - first).dot(_along))
		_stop_spots.append(middle + _side * 11.0)
		_doors.append(18.0 if stop in ["base", "highdeck"] else 11.0)
	_turn_up = Basis.looking_at(_along, Vector3.UP)
	_turn_down = Basis.looking_at(-_along, Vector3.UP)
	var gap: float = SPACING[plan.kind]
	_count = int(2.0 * _length / gap)
	var spots: Array[Transform3D] = []
	spots.resize(_count)
	_on_wheels.resize(_count)
	_cars = Kit.many(self, plan.kind, spots, "sky").multimesh
	var random := RandomNumberGenerator.new()
	random.seed = hash(plan.name)
	for i in _count:
		var swing := Spring.new(1.75, 0.035)
		swing.at = Vector3(random.randf_range(-0.02, 0.02), 0.0, random.randf_range(-0.03, 0.03))
		_swings.append(swing)
	if plan.kind == "chair":
		var tints: Array[Color] = []
		for i in _count * 2:
			tints.append(Crowd.JACKETS[random.randi() % Crowd.JACKETS.size()])
		_guests = Throng.new()
		add_child(_guests)
		_guests.setup(tints, random)


func _physics_process(delta: float) -> void:
	var wanted := SPEED
	if _car >= 0:
		wanted = HURRY_SPEED if hurry else RIDE_SPEED
		for stop in _stops:
			var left := absf(stop - _place_of(_car).x)
			wanted = minf(wanted, maxf(3.0 if stop == _stops[_goal] else 9.0, left * 0.6))
	elif _is_waited_for():
		# Fetch the next car quickly, then let it roll in slowly.
		wanted = clampf(_next_car() * 0.9, 3.5, FETCH_SPEED)
	_speed = move_toward(_speed, wanted, 16.0 * delta)
	_travel = fmod(_travel + _speed * delta, 2.0 * _length)
	_shown = _travel
	if _is_waited_for():
		_try_boarding()
	elif _car >= 0 and absf(_stops[_goal] - _place_of(_car).x) < 1.2:
		rider.hop_off()


func _is_waited_for() -> bool:
	return rider != null and rider.lift == self and rider.is_at_car()


func _process(delta: float) -> void:
	# Between movement steps, show the cars where they are about to be.
	var ahead := Engine.get_physics_interpolation_fraction() - 1.0
	_shown = _travel + _speed * ahead / Engine.physics_ticks_per_second
	_time += delta
	var pulled := (_speed - _speed_before) / maxf(delta, 0.001)
	_speed_before = _speed
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	if _guests:
		_guests.begin()
	var round_trip := 2.0 * _length
	var gap := round_trip / _count
	var right := _side * LANE
	var last := _line.size() - 1
	for i in _count:
		var s := fposmod(_shown + i * gap, round_trip)
		var going_up := s < _length
		var k := (s if going_up else round_trip - s) / _length * last
		var piece := mini(int(k), last - 1)
		var spot := _line[piece].lerp(_line[piece + 1], k - piece)
		spot += right if going_up else -right
		var away := spot.distance_squared_to(eye)
		var at := Transform3D(_turn_up if going_up else _turn_down, spot)
		if away < DETAIL * DETAIL or i == _car:
			_sway(i, delta, pulled)
			var swing := _swings[i].at
			at.basis *= Basis(Vector3.RIGHT, swing.x) * Basis(Vector3.BACK, swing.z)
		_cars.set_instance_transform(i, at)
		if _guests and away < GUESTS * GUESTS and i % 3 != 0 and i != _car:
			# Every third chair is empty; the player's chair always has room.
			for side in 2:
				var seat_at := at.translated_local(Vector3([-1.29, 0.43][side], -5.12, -0.02))
				var t := _time * 0.13 + i * 0.37 + side * 0.5
				_guests.put(
					i * 2 + side, seat_at, People.moment("sit", t, _guests.style(i * 2 + side))
				)
	if _guests:
		_guests.finish()


## Cars are weights on a rod: they lag behind when the cable speeds up, knock on the wheels of every
## tower and lean in the wind.
func _sway(i: int, delta: float, pulled: float) -> void:
	var place := _place_of(i)
	var push := Vector3(clampf(pulled, -9.0, 9.0) * -0.045, 0.0, 0.0)
	push.z += (sin(_time * 0.35 + i * 0.5) + sin(_time * 0.93 + i * 1.3) * 0.6) * 0.035
	var on_wheels := false
	for tower in _towers:
		var away := (place.x - tower) * place.y
		if away > 0.0 and away < _speed * 0.25:
			push += Vector3(0.22, 0.0, 0.10 if i % 2 else -0.10) * _speed / RIDE_SPEED
			on_wheels = true
	if on_wheels and _on_wheels[i] == 0:
		Soundscape.hit("clack", car_transform(i).origin, 0.55 if i == _car else 0.4)
	_on_wheels[i] = int(on_wheels)
	_swings[i].step(minf(delta, 0.05), push)


## The nearest stop from where one can get on, or -1. No need to climb the stairs: the rider does
## that alone.
func station_near(at: Vector3) -> int:
	for i in _stops.size():
		var spot := _stop_spots[i] - _side * 6.0
		var is_level := at.y - spot.y > -16.0 and at.y - spot.y < 9.0
		if is_level and Vector2(at.x - spot.x, at.z - spot.z).length() < WELCOME:
			return i
	return -1


## Which platform the player is standing on, or -1.
func stop_at(at: Vector3) -> int:
	for i in _stops.size():
		var spot := _stop_spots[i] - _side * 8.0
		if absf(at.y - spot.y) < 3.0 and Vector2(at.x - spot.x, at.z - spot.z).length() < 17.0:
			return i
	return -1


func stop_near(at: Vector3) -> Vector3:
	for i in _stops.size():
		var spot := _stop_spots[i] - _side * 11.0
		if Vector2(at.x - spot.x, at.z - spot.z).length() < 11.0:
			return _stop_spots[i] - _side * 2.0
	return Vector3.INF


## Up from every stop except the top one.
func goes_up_from(stop: int) -> bool:
	return stop < _stops.size() - 1


func ask(who: Rider, up_the_hill: bool) -> void:
	var stop := station_near(who.position)
	if stop < 0:
		return
	rider = who
	_goes_up = up_the_hill
	rider.wait_for(self, _way_to_car(who.position, stop))


## Round the station if need be, up the stairs and across the platform to where the cars stop.
func _way_to_car(from: Vector3, stop: int) -> Array[Vector3]:
	var middle := _stop_spots[stop] - _side * 11.0
	var door := _doors[stop]
	var long := 12.0 if door > 12.0 else 8.0
	var p := from - middle
	var x := p.dot(_side)
	var z := -p.dot(_along)
	var points: Array[Vector2] = []
	var is_on_deck := from.y > middle.y - 1.0 and x < door + 1.0 and absf(z) < long + 1.0
	if not is_on_deck:
		var near := signf(z) * (long + 3.5) if z != 0.0 else long + 3.5
		if x < door + 2.5:
			if x < -10.0 and absf(z) < long + 3.0:
				points.append(Vector2(-12.5, near))
			points.append(Vector2(door + 5.0, near))
		points.append(Vector2(door + 7.0, 0.0))
		points.append(Vector2(door - 0.5, 0.0))
	points.append(Vector2(6.4 if _goes_up else 0.6, 0.0))
	var path: Array[Vector3] = []
	for point in points:
		path.append(middle + _side * point.x - _along * point.y)
	return path


## Where somebody looks who waits here: at the cars coming in.
func facing() -> float:
	return atan2(_side.x, _side.z)


## From the cars towards the stairs.
func way_out() -> Vector3:
	return _side


## Metres until the next car that goes the right way reaches the platform.
func _next_car() -> float:
	var here := _stops[stop_at(rider.position)] if stop_at(rider.position) >= 0 else 0.0
	var goal := here if _goes_up else 2.0 * _length - here
	var gap := 2.0 * _length / _count
	return fposmod(goal - _travel, gap)


func release() -> void:
	if _car >= 0:
		_swings[_car].speed += Vector3(-0.06, 0.0, 0.18)
	_car = -1
	hurry = false


func seat() -> Transform3D:
	var at := car_transform(_car)
	return at.translated_local(Vector3(0.0, -FLOOR[plan.kind], 0.0))


func car_transform(i: int) -> Transform3D:
	var place := _place_of(i)
	var going_up := place.y > 0.0
	var at := _point(place.x) + _side * (LANE if going_up else -LANE)
	var way := _along if going_up else -_along
	var swing := _swings[i].at
	var turn := Basis.looking_at(way, Vector3.UP)
	turn = turn * Basis(Vector3.RIGHT, swing.x) * Basis(Vector3.BACK, swing.z)
	return Transform3D(turn, at)


## x: distance from the bottom, y: 1 on the way up, -1 on the way down.
func _place_of(i: int) -> Vector2:
	var s := fposmod(_shown + i * 2.0 * _length / _count, 2.0 * _length)
	return Vector2(s, 1.0) if s < _length else Vector2(2.0 * _length - s, -1.0)


func _try_boarding() -> void:
	var stop := stop_at(rider.position)
	if stop < 0:
		rider.state = Rider.State.WALK
		return
	if _speed > 8.0:
		return
	for i in _count:
		var place := _place_of(i)
		if (place.y > 0.0) == _goes_up and absf(place.x - _stops[stop]) < 2.5:
			_car = i
			_goal = _stops.size() - 1 if _goes_up else 0
			_swings[i].speed += Vector3(0.05, 0.0, 0.14 if _goes_up else -0.14)
			rider.board(self)
			return


func _point(s: float) -> Vector3:
	var i := clampf(s / _length, 0.0, 1.0) * (_line.size() - 1)
	var k := mini(int(i), _line.size() - 2)
	return _line[k].lerp(_line[k + 1], i - k)


func _string_cables(supports: Array) -> void:
	var first := Land.vec(supports[0].p)
	var rough: Array[Vector3] = []
	for i in supports.size() - 1:
		var a := Land.vec(supports[i].p)
		var b := Land.vec(supports[i + 1].p)
		var steps := maxi(2, int(a.distance_to(b) / 5.0))
		for k in steps:
			var t := float(k) / steps
			var at := a.lerp(b, t)
			at.y -= a.distance_to(b) * 0.055 * t * (1.0 - t)
			rough.append(at)
	rough.append(Land.vec(supports[-1].p))
	_length = ((rough[-1] - first) * Vector3(1, 0, 1)).length()
	var k := 0
	for i in 401:
		var s := _length * i / 400.0
		while k < rough.size() - 2 and ((rough[k + 1] - first) * Vector3(1, 0, 1)).length() < s:
			k += 1
		var a := ((rough[k] - first) * Vector3(1, 0, 1)).length()
		var b := ((rough[k + 1] - first) * Vector3(1, 0, 1)).length()
		_line.append(rough[k].lerp(rough[k + 1], clampf((s - a) / maxf(b - a, 0.01), 0.0, 1.0)))
	# Cable cars hang between two ropes, chairs on one.
	var ropes: Array[float] = [-LANE, LANE]
	if plan.kind == "cabin":
		ropes = [-LANE - 0.34, -LANE + 0.34, LANE - 0.34, LANE + 0.34]
	for lane in ropes:
		var rope := PackedVector3Array()
		for at in _line:
			rope.append(at + _side * lane + Vector3.UP * 0.03)
		add_child(Cable.make(rope, 0.045, Color("23282f")))


## Lattice towers for the cable car, round posts for the chairs: the nearest of a few models,
## stretched a little to fit.
func _put_up_pylons(supports: Array) -> void:
	var is_chair: bool = plan.kind == "chair"
	var spots := {}
	var heads: Array[Transform3D] = []
	var turn := Basis.looking_at(_along, Vector3.UP)
	for support: Dictionary in supports:
		if support.station != "":
			continue
		var top := Land.vec(support.p)
		var foot := Vector3(top.x, support.ground, top.z)
		var tall := top.y - 1.05 - foot.y
		var is_post := is_chair and tall < HIGHEST_POST
		var sizes := POSTS if is_post else TOWERS
		var best := 0
		for i in sizes.size():
			if absf(log(tall / sizes[i])) < absf(log(tall / sizes[best])):
				best = i
		var id := ("post_%d" if is_post else "tower_%d") % best
		var stretched := turn.scaled_local(Vector3(1.0, tall / sizes[best], 1.0))
		var kind: Array[Transform3D] = spots.get_or_add(id, [] as Array[Transform3D])
		kind.append(Transform3D(stretched, foot))
		heads.append(Transform3D(turn, top))
		_towers.append((top - Land.vec(supports[0].p)).dot(_along))
		land.add_solid(foot, 0.9 if is_post else 1.9, top.y)
	for id: String in spots:
		Kit.many(self, id, spots[id])
	Kit.many(self, "head_chair" if is_chair else "head", heads, "sky")
