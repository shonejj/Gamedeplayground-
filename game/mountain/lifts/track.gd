class_name Track
extends RefCounted
## The round trip of a lift's cars: up along the cable, around the big wheel, down and around again.
##
## Places on it are counted in seconds, as if the lift always ran at its usual speed. All cars drive
## the same way with the same time between them. So they are close together in the stations, where
## they are slow, and spread out on the cable, as on real lifts whose cars let go of it to stop.

const LANE := 3.4  # each cable hangs so far from the middle, as in tools/world/ropeway.py
const FAST := {"cabin": 7.0, "chair": 5.2}  # metres per second on the cable
const SLOW := 1.3  # and in a station
const PUSH := 0.9  # metres per second squared in between
const LEVEL := 2.0  # metres before a station in which cars are slow already
const FINE := 0.25  # metres between points where the way bends or cars change their speed
const COARSE := 1.0
const BEAT := 0.1  # seconds between two places that are kept

var lap := 0.0  # seconds for one round
var length := 0.0  # metres from the first to the last stop, on the map
var up: PackedFloat32Array = []  # when a car stands at each stop, on its way up
var down: PackedFloat32Array = []
var towers: PackedFloat32Array = []  # when a car rolls over a pylon, sorted
var wheels: Array[Vector3] = []  # the middle of the big wheel at the bottom and at the top
var way := Vector3.ZERO  # uphill, level
var side := Vector3.ZERO  # to the right when looking uphill

var _first: Vector3
var _line: PackedFloat32Array
var _fast := 0.0
var _slow_spots: Array[Vector2] = []  # where stations are: middle and half length
var _beat := BEAT
var _spots: PackedVector3Array = []
var _turns: PackedFloat32Array = []
var _free: PackedFloat32Array = []  # 0 in a station, 1 at full speed


## ends: how far behind the first and the last stop the big wheels are. halves: half the length of
## each station.
func _init(
	plan: Dictionary, marks: PackedFloat32Array, halves: Array[float], ends: Vector2
) -> void:
	_first = Land.vec(plan.supports[0].p)
	var last := Land.vec(plan.supports[-1].p)
	way = ((last - _first) * Vector3(1, 0, 1)).normalized()
	side = way.cross(Vector3.UP)
	length = ((last - _first) * Vector3(1, 0, 1)).length()
	_line = PackedFloat32Array(plan.line)
	_fast = FAST[plan.kind]
	for i in marks.size():
		_slow_spots.append(Vector2(marks[i], halves[i] + LEVEL))
	wheels = [middle(-ends.x), middle(length + ends.y)]
	_drive_round(marks, ends, plan.supports)


## The cable half way between the lanes, so many metres from the first stop.
func middle(q: float) -> Vector3:
	return _first + way * q + Vector3.UP * (high(q) - _first.y)


## Height of the cable, a smooth curve through the points of the plan.
func high(q: float) -> float:
	var k := clampf(q / length, 0.0, 1.0) * (_line.size() - 1)
	var i := mini(int(k), _line.size() - 2)
	return cubic_interpolate(
		_line[i], _line[i + 1], _line[maxi(i - 1, 0)], _line[mini(i + 2, _line.size() - 1)], k - i
	)


## Where a car hangs on the cable at a moment of its round.
func at(when: float) -> Vector3:
	var k := when / _beat
	var i := int(k)
	return _spots[i].lerp(_spots[i + 1], k - i)


## Which way it looks there, as a turn around the upright.
func turn_at(when: float) -> float:
	var k := when / _beat
	var i := int(k)
	return lerpf(_turns[i], _turns[i + 1], k - i)


## 0 in a station, 1 at full speed.
func free_at(when: float) -> float:
	var k := when / _beat
	var i := int(k)
	return lerpf(_free[i], _free[i + 1], k - i)


## Metres per second for a lift that runs at its usual speed.
func pace_at(when: float) -> float:
	return lerpf(SLOW, _fast, free_at(when))


## Seconds until a car gets from one moment of the round to another.
func until(from: float, to: float) -> float:
	return fposmod(to - from, lap)


func _is_slow(q: float) -> bool:
	return _slow_spots.any(func(spot: Vector2) -> bool: return absf(q - spot.x) < spot.y)


func _drive_round(marks: PackedFloat32Array, ends: Vector2, supports: Array) -> void:
	var round_trip := Round.new()
	var from := -ends.x
	var to := length + ends.y
	var uphill := atan2(-way.x, -way.z)
	var steps: Array[float] = [from]
	while steps[-1] < to:
		var near := _slow_spots.any(
			func(spot: Vector2) -> bool: return absf(steps[-1] - spot.x) < spot.y + 40.0
		)
		steps.append(minf(steps[-1] + (FINE if near else COARSE), to))
	var bends := int(PI * LANE / FINE)
	for q in steps:
		round_trip.add(middle(q) + side * LANE, uphill, _is_slow(q))
	for i in range(1, bends):
		var a := PI * i / bends
		var out := side * cos(a) + way * sin(a)
		round_trip.add(wheels[1] + out * LANE, uphill + a, true)
	steps.reverse()
	for q in steps:
		round_trip.add(middle(q) - side * LANE, uphill + PI, _is_slow(q))
	for i in range(1, bends + 1):
		var a := PI * i / bends
		var out := -side * cos(a) - way * sin(a)
		round_trip.add(wheels[0] + out * LANE, uphill + PI + a, true)
	round_trip.set_pace(_fast)
	lap = round_trip.when[-1]
	_beat = lap / ceilf(lap / BEAT)
	_keep(round_trip)
	# When cars pass the stops and the pylons.
	var there := func(q: float, goes_up: bool) -> float:
		var i := steps.bsearch_custom(q, func(a: float, b: float) -> bool: return a > b)
		var k := steps.size() - 1 - i if goes_up else i + steps.size() + bends - 1
		return round_trip.when[clampi(k, 0, round_trip.when.size() - 1)]
	for q in marks:
		up.append(there.call(q, true))
		down.append(there.call(q, false))
	for support: Dictionary in supports:
		if support.station == "":
			var q := (Land.vec(support.p) - _first).dot(way)
			towers.append(there.call(q, true))
			towers.append(there.call(q, false))
	towers.sort()


## Rows for quick answers: one for every tenth of a second.
func _keep(round_trip: Round) -> void:
	var count := roundi(lap / _beat)
	var i := 0
	for k in count + 2:
		var t := minf(k * _beat, lap - 0.0001)
		while round_trip.when[i + 1] < t:
			i += 1
		var a := round_trip.when[i]
		var part := (t - a) / maxf(round_trip.when[i + 1] - a, 0.00001)
		_spots.append(round_trip.spots[i].lerp(round_trip.spots[i + 1], part))
		_turns.append(lerpf(round_trip.turns[i], round_trip.turns[i + 1], part))
		var pace := lerpf(round_trip.pace[i], round_trip.pace[i + 1], part)
		_free.append(clampf((pace - SLOW) / (_fast - SLOW), 0.0, 1.0))


## The way as points, and how fast cars are there.
class Round:
	var spots: PackedVector3Array = []
	var turns: PackedFloat32Array = []
	var pace: PackedFloat32Array = []  # metres per second
	var when: PackedFloat32Array = []  # seconds since the first point

	func add(spot: Vector3, turn: float, is_slow: bool) -> void:
		spots.append(spot)
		turns.append(turn)
		pace.append(SLOW if is_slow else INF)

	## As fast as allowed without a jerk, before and after every station.
	func set_pace(fast: float) -> void:
		var count := spots.size()
		for i in count:
			pace[i] = minf(pace[i], fast)
		for i in range(1, count):
			var far := spots[i].distance_to(spots[i - 1])
			pace[i] = minf(pace[i], sqrt(pace[i - 1] * pace[i - 1] + 2.0 * PUSH * far))
		for i in range(count - 2, -1, -1):
			var far := spots[i].distance_to(spots[i + 1])
			pace[i] = minf(pace[i], sqrt(pace[i + 1] * pace[i + 1] + 2.0 * PUSH * far))
		when.append(0.0)
		for i in range(1, count):
			var far := spots[i].distance_to(spots[i - 1])
			when.append(when[i - 1] + far * 2.0 / (pace[i] + pace[i - 1]))
