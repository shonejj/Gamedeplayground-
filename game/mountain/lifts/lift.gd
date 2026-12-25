class_name Lift
extends Node3D
## A cable car or chair lift you can ride up or down. All its cars follow one round trip (Track) and
## one clock. The clock runs faster on a ride, slower near the stops, and stands still while the
## player gets in or out.

const WELCOME := 38.0  # metres around a station from which you can get on
const LONGEST := 78.0  # seconds a ride may take between two stations, about
const RUSH := 1.8  # so much quicker with "hurry"
const FASTEST := 7.0  # times the usual speed, whatever the length
const THROUGH := 2.4  # and this in a station on the way
const FETCH := 3.0  # while somebody waits

@export var land: Land

var plan: Dictionary
var rider: Rider
var hurry := false
var track: Track
var cars := Cars.new()
var stations: Array[Station] = []
var doors: PackedFloat32Array = []  # moments of the round at which doors are open
var car := -1  # the player's
var rate := 1.0  # how fast the clock runs
var rate_change := 0.0  # per second

var _clock := 0.0
var _clock_before := 0.0
var _goal := 0.0  # the moment of the round where the ride ends
var _ride_rate := 2.0
var _goes_up := true
var _stop := 0
var _is_held := false
var _wheels: MultiMesh
var _wheel_turn := 0.0
var _whole: AABB


func _ready() -> void:
	process_priority = -1  # first the cars, then who rides in them, then the camera
	process_physics_priority = -1
	var first := Land.vec(plan.supports[0].p)
	var last := Land.vec(plan.supports[-1].p)
	var along := ((last - first) * Vector3(1, 0, 1)).normalized()
	var marks := PackedFloat32Array()
	var halves: Array[float] = []
	for stop: String in plan.stops:
		var station := Station.new(stop, atan2(first.x - last.x, first.z - last.z))
		stations.append(station)
		marks.append((station.place.origin - first).dot(along))
		halves.append(station.half)
		station.add_solids(land)
	track = Track.new(plan, marks, halves, Vector2(stations[0].wheel(), stations[-1].wheel()))
	for i in stations.size():
		doors.append(boarding(i, true))
		if boarding(i, false) != boarding(i, true):
			doors.append(boarding(i, false))
	_whole = AABB(first, Vector3.ZERO).expand(last).grow(60.0)
	Pylons.string_cable(self)
	Pylons.put_up(self)
	_add_wheels()
	add_child(cars)
	cars.setup(self)


func _add_wheels() -> void:
	var spots: Array[Transform3D] = []
	for i in 2:
		var turn := stations[-i].place.basis * Basis(Vector3.UP, PI * i)
		spots.append(Transform3D(turn, track.wheels[i]))
	Kit.many(self, "drive", spots, "sky")
	_wheels = Kit.many(self, "wheel", spots, "sky").multimesh


## The moment of the round at which people get in at a stop. At both ends they do it where the car
## has just come in, next to the stairs, and ride around the wheel. Only half way down the mountain
## is it on the other side.
func boarding(stop: int, goes_up: bool) -> float:
	var is_end := stop == 0 or stop == stations.size() - 1
	return track.up[stop] if goes_up or is_end else track.down[stop]


## Whether the player gets in on the far side of the lanes.
func is_far_side(stop: int, goes_up: bool) -> bool:
	return not goes_up and stop > 0 and stop < stations.size() - 1


func _physics_process(delta: float) -> void:
	var before := rate
	_clock_before = _clock
	rate = move_toward(rate, _wanted_rate(), (1.7 if rate < _wanted_rate() else 4.0) * delta)
	if _is_held:
		rate = 0.0
	_clock += rate * delta
	rate_change = (rate - before) / delta
	if _is_fetching():
		_let_in()
	elif car >= 0 and not _is_held:
		_notice_arrival()
	if _clock_before > track.lap:
		_clock -= track.lap
		_clock_before -= track.lap
	if rider and rider.state == Rider.State.WALK:
		_push_aside()


## The clock between two movement steps, for drawing.
func shown_clock() -> float:
	return lerpf(_clock_before, _clock, Engine.get_physics_interpolation_fraction())


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	cars.show_all(shown_clock(), delta, eye)
	_wheel_turn = fposmod(_wheel_turn + rate * Track.SLOW / Track.LANE * delta, TAU)
	for i in 2:
		if eye.distance_squared_to(track.wheels[i]) < 90000.0:
			var turn := Basis(Vector3.UP, _wheel_turn)
			_wheels.set_instance_transform(i, Transform3D(turn, track.wheels[i]))


func _is_fetching() -> bool:
	return rider != null and rider.lift == self and car < 0 and rider.passenger.is_close()


## How fast the lift should run just now.
func _wanted_rate() -> float:
	if car < 0:
		if not _is_fetching():
			return 1.0
		return minf(0.3 + _next_car().y * 1.1, FETCH)
	var when := moment_of(car)
	var left := track.until(when, _goal)
	# In front of a station it slows down in time, and rolls out softly at the end.
	var free := minf(track.free_at(when), track.free_at(fposmod(when + rate * 1.3, track.lap)))
	var wanted := lerpf(THROUGH, _ride_rate * (RUSH if hurry else 1.0), free)
	return minf(minf(wanted, FASTEST), 0.3 + left * 1.0)


## The moment of the round a car is at.
func moment_of(i: int, clock := _clock) -> float:
	return fposmod(clock + i * cars.apart, track.lap)


## x: the car that comes to the player next. y: seconds until then.
func _next_car() -> Vector2:
	var there := boarding(_stop, _goes_up)
	var left := fposmod(there - _clock, cars.apart)
	return Vector2(posmod(roundi((there - _clock - left) / cars.apart), cars.count), left)


func _let_in() -> void:
	var next := _next_car()
	if next.y > rate / Engine.physics_ticks_per_second * 1.5 or not rider.passenger.is_waiting():
		return
	# It stands exactly in front of the player now.
	_clock += next.y
	car = int(next.x)
	hold(true)
	rider.passenger.get_in(self)


## Stand still, for as long as somebody gets in or out.
func hold(on: bool) -> void:
	_is_held = on
	if on:
		rate = 0.0


func _notice_arrival() -> void:
	var left := track.until(moment_of(car), _goal)
	if left < rate / Engine.physics_ticks_per_second * 1.5:
		_clock += left
		hold(true)
		rider.passenger.get_out()


## A press on the way: at a platform the car stops there. Returns whether it does.
func stop_here() -> bool:
	var when := moment_of(car)
	for i in stations.size():
		for goes_up: bool in [true, false]:
			var left := track.until(when, boarding(i, goes_up))
			if left < 5.0:
				_goal = boarding(i, goes_up)
				return true
	return false


## The nearest stop from where one can get on, or -1. No need to climb the stairs: the rider does
## that alone.
func station_near(at: Vector3) -> int:
	for i in stations.size():
		var spot := stations[i].on_deck(5.0, 0.0)
		var is_level := at.y - spot.y > -16.0 and at.y - spot.y < 9.0
		if is_level and Vector2(at.x - spot.x, at.z - spot.z).length() < WELCOME:
			return i
	return -1


## Which platform the player is standing on, or -1.
func stop_at(at: Vector3) -> int:
	for i in stations.size():
		if stations[i].is_on_deck(at):
			return i
	return -1


## Up from every stop except the top one.
func goes_up_from(stop: int) -> bool:
	return stop < stations.size() - 1


func ask(who: Rider, up_the_hill: bool) -> void:
	var stop := station_near(who.position)
	if stop < 0:
		return
	rider = who
	_stop = stop
	_goes_up = up_the_hill
	var spot := waiting_spot() * (-1.0 if is_far_side(stop, up_the_hill) else 1.0)
	var path := stations[stop].way_in(who.position, spot)
	rider.wait_for(self, path)


## Beside the lane, seen from the station: at the door of a cabin, or a step before a chair.
func waiting_spot() -> Vector2:
	return Vector2(5.9, 0.0) if plan.kind == "cabin" else Vector2(6.1, -1.1)


## The way the player looks while waiting: at the cars coming in.
func facing() -> float:
	var here := cars.place_of(int(_next_car().x), _clock).origin
	var to := here - rider.position
	return atan2(-to.x, -to.z)


## The player sits: off it goes, to the end of the line.
func depart() -> void:
	var end := stations.size() - 1 if _goes_up else 0
	_goal = boarding(end, _goes_up)
	var stretch := track.until(moment_of(car), _goal)
	_ride_rate = clampf(stretch / LONGEST, 1.6, FASTEST / RUSH)
	hold(false)
	cars.kick(car, Vector3(0.05, 0.0, 0.10))


func release() -> void:
	if car >= 0:
		cars.kick(car, Vector3(-0.06, 0.0, 0.14))
	car = -1
	hurry = false
	hold(false)


## Where the player's feet are in the car, at the last movement step or in the picture.
func seat(is_shown := false) -> Transform3D:
	var at := cars.place_of(car, shown_clock() if is_shown else _clock)
	return at.translated_local(Cars.PLACE[plan.kind])


func car_transform(i: int) -> Transform3D:
	return cars.place_of(i, _clock)


## Nobody walks through a car: it pushes them out of its lane, gently.
func _push_aside() -> void:
	if not _whole.has_point(rider.position) or stop_at(rider.position) < 0:
		return
	for i in cars.count:
		var when := moment_of(i)
		if track.free_at(when) > 0.01:
			continue
		var off := rider.position - track.at(when)
		if absf(off.x) + absf(off.z) > 5.0:
			continue
		var p := off.rotated(Vector3.UP, -track.turn_at(when))
		var deep := Vector2(1.95 if plan.kind == "chair" else 1.45, 1.8) + Vector2.ONE * 0.4
		deep -= Vector2(absf(p.x), absf(p.z))
		if deep.x > 0.0 and deep.y > 0.0:
			var out := Vector3(signf(p.x) * minf(deep.x, 0.12), 0.0, 0.0)
			rider.position += out.rotated(Vector3.UP, track.turn_at(when))
