class_name Lift
extends Node3D
## A cable car or chair lift: pylons, two moving cables and cars you can ride up or down.

const LANE := 3.4  # cables hang this far from the middle
const SPEED := 6.5
const RIDE_SPEED := 15.0
const HURRY_SPEED := 30.0
const SPACING := {"cabin": 78.0, "chair": 34.0}
const FLOOR := {"cabin": 5.5, "chair": 5.35}  # from the cable to the passenger's feet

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
var _count := 0
var _cars: MultiMesh
var _guests: MultiMesh
var _car := -1
var _goal := 0
var _stops: Array[float] = []
var _stop_spots: Array[Vector3] = []
var _goes_up := true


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
	var gap: float = SPACING[plan.kind]
	_count = int(2.0 * _length / gap)
	var spots: Array[Transform3D] = []
	spots.resize(_count)
	_cars = Kit.many(self, plan.kind, spots, "sky").multimesh
	if plan.kind == "chair":
		var tints: Array[Color] = [
			Color("d9573f"), Color("3b6fd1"), Color("f0b429"), Color("2fa39b"), Color("8a5bb5")
		]
		_guests = Kit.many(self, "person_sit", spots, "sky", tints).multimesh


func _physics_process(delta: float) -> void:
	var wanted := SPEED
	if _car >= 0:
		wanted = HURRY_SPEED if hurry else RIDE_SPEED
		for stop in _stops:
			var left := absf(stop - _place_of(_car).x)
			wanted = minf(wanted, maxf(3.0 if stop == _stops[_goal] else 9.0, left * 0.6))
	elif rider and rider.state == Rider.State.WAIT and rider.lift == self:
		wanted = RIDE_SPEED
	_speed = move_toward(_speed, wanted, 12.0 * delta)
	_travel = fmod(_travel + _speed * delta, 2.0 * _length)
	_shown = _travel
	if rider == null:
		return
	if rider.state == Rider.State.WAIT and rider.lift == self:
		_try_boarding()
	elif _car >= 0 and absf(_stops[_goal] - _place_of(_car).x) < 1.2:
		rider.hop_off()


func _process(_delta: float) -> void:
	# Between movement steps, show the cars where they are about to be.
	var ahead := Engine.get_physics_interpolation_fraction() - 1.0
	_shown = _travel + _speed * ahead / Engine.physics_ticks_per_second
	for i in _count:
		var at := car_transform(i)
		_cars.set_instance_transform(i, at)
		if _guests:
			# Every third chair down is empty; the player's chair always has room.
			var shown := 1.0 if i % 3 != 0 and i != _car else 0.0001
			var seat := at.translated_local(Vector3(-0.8 if i % 2 else 0.9, -4.42, -0.1))
			_guests.set_instance_transform(i, seat.scaled_local(Vector3.ONE * shown))


## Which stop the player is standing at, or -1.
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
	rider = who
	_goes_up = up_the_hill
	rider.wait_for(self)


func release() -> void:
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
	var swing := sin(Time.get_ticks_msec() * 0.0011 + i * 1.7) * 0.025
	var turn := Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, swing)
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
	for i in _count:
		var place := _place_of(i)
		if (place.y > 0.0) == _goes_up and absf(place.x - _stops[stop]) < 7.0:
			_car = i
			_goal = _stops.size() - 1 if _goes_up else 0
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
	for lane: float in [-LANE, LANE]:
		var rope := PackedVector3Array()
		for at in _line:
			rope.append(at + _side * lane + Vector3.UP * 0.1)
		add_child(Cable.make(rope, 0.09, Color("2c3444")))


func _put_up_pylons(supports: Array) -> void:
	var masts: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var feet: Array[Transform3D] = []
	var turn := Basis.looking_at(_along, Vector3.UP)
	for support: Dictionary in supports:
		if support.station != "":
			continue
		var top := Land.vec(support.p)
		var ground: float = support.ground
		var tall := top.y - 1.6 - ground
		var pieces := maxi(1, roundi(tall / 6.0))
		for i in pieces:
			var low := ground + tall * i / pieces
			var width := lerpf(1.5, 0.85, float(i) / pieces)
			var size := Vector3(width, tall / pieces / 6.0, width)
			masts.append(Transform3D(turn.scaled_local(size), Vector3(top.x, low, top.z)))
		heads.append(Transform3D(turn, top))
		feet.append(Transform3D(turn, Vector3(top.x, ground, top.z)))
		land.add_solid(Vector3(top.x, ground, top.z), 1.9, top.y)
	Kit.many(self, "mast", masts)
	Kit.many(self, "mast_head", heads, "sky")
	Kit.many(self, "mast_foot", feet)
