class_name Passenger
extends RefCounted
## The player as a guest of a lift: walks to the platform alone, waits, gets in, rides, gets out.
## Every way is walked with real steps, and the car stands still meanwhile.

enum Step { NONE, COME, WAIT, GET_IN, RIDE, GET_OUT }

const HASTE := 1.1  # times the running speed, on the way to the platform
const STROLL := 3.0  # metres per second between platform and car
const CLOSE := 9.0  # metres of way left when the next car is fetched
const SIT_TIME := 0.55
const STUCK := 1.2  # seconds without getting on, then the way leads through whatever it is
const PLATFORM := 6.2  # how far out somebody has got out for good

var step := Step.NONE

var _rider: Rider
var _path: Array[Vector3] = []
var _let_go := false  # of the stick, since asking for a lift
var _stuck := 0.0
var _nearest := INF  # to the next point of the way, so far
var _side := 0.0  # on which things are walked around, kept until clear of them
var _clear := 0.0  # seconds since the last touch
var _down := 0.0  # 0 standing in front of the chair, 1 sitting
var _from := Vector3.ZERO  # where the player stood before sitting down


func _init(rider: Rider) -> void:
	_rider = rider


func come(path: Array[Vector3]) -> void:
	step = Step.COME
	_path = path
	_let_go = false
	_stuck = 0.0
	_nearest = INF


## Nearly there: time to fetch a car.
func is_close() -> bool:
	if step == Step.WAIT:
		return true
	if step != Step.COME:
		return false
	var left := 0.0
	var at := _rider.position
	for point in _path:
		left += at.distance_to(point)
		at = point
	return left < CLOSE


func is_waiting() -> bool:
	return step == Step.WAIT


func forget() -> void:
	step = Step.NONE
	_path.clear()


## On foot, to the car, into it or out of it.
func walk(delta: float) -> void:
	var lift := _rider.lift
	var is_free := step == Step.COME
	if _go(delta, Afoot.RUN_SPEED * HASTE if is_free else STROLL):
		match step:
			Step.COME:
				step = Step.WAIT
			Step.WAIT:
				_look_to(lift.facing(), 6.0, delta)
			Step.GET_IN:
				_take_seat(delta)
			Step.GET_OUT:
				_leave()
				return
	if step == Step.GET_OUT and _is_clear() and _rider.wants_to_go():
		_leave()
		return
	# Any new push on the stick means the player has changed their mind.
	if step == Step.COME or step == Step.WAIT:
		_let_go = _let_go or not _rider.wants_to_go()
		if (_let_go and _rider.wants_to_go()) or _rider.wants_to_jump():
			_leave()


## Follows the way with real steps, around whatever stands in it. Returns whether it is done.
func _go(delta: float, fastest: float) -> bool:
	var want := Vector3.ZERO
	var is_done := _path.is_empty()
	if not is_done:
		var to := (_path[0] - _rider.position) * Vector3(1, 0, 1)
		var is_last := _path.size() == 1
		if to.length() < (0.10 if is_last else 0.9):
			_path.pop_front()
			_stuck = 0.0
			_nearest = INF
		else:
			var slow := 1.0 + to.length() * 3.5 if is_last else INF
			want = to.normalized() * minf(fastest, slow)
			_look_to(atan2(-to.x, -to.z), 9.0, delta)
	var flat := Vector3(_rider.velocity.x, 0.0, _rider.velocity.z)
	_rider.velocity = flat.lerp(want, 1.0 - exp(-12.0 * delta))
	_rider.position += _rider.velocity * delta
	if step == Step.COME and want != Vector3.ZERO:
		_walk_around(want, delta)
	_rider.stand_here()
	return is_done


## Two things side by side would send somebody to and fro between them, so the side is kept.
func _walk_around(want: Vector3, delta: float) -> void:
	if _stuck > STUCK:
		return
	_clear += delta
	if _clear > 0.4:
		_side = 0.0
	var hit := _rider.land.touching(_rider.position, 0.42)
	if hit.z > 0.0:
		var out := Vector3(_rider.position.x - hit.x, 0.0, _rider.position.z - hit.y).normalized()
		_rider.position += out * hit.z
		var along := out.cross(Vector3.UP)
		if _side == 0.0:
			_side = 1.0 if along.dot(want) >= 0.0 else -1.0
		_clear = 0.0
		_rider.position += along * _side * want.length() * 0.6 * delta
	var left := Vector2(_path[0].x - _rider.position.x, _path[0].z - _rider.position.z).length()
	_stuck += delta
	if left < _nearest - 0.02:
		_nearest = left
		_stuck = 0.0


func _look_to(where: float, quick: float, delta: float) -> void:
	_rider.heading = lerp_angle(_rider.heading, where, 1.0 - exp(-quick * delta))


## The car stands in front of the player.
func get_in(lift: Lift) -> void:
	step = Step.GET_IN
	_down = 0.0
	var car := lift.car_transform(lift.car)
	var inside := lift.seat().origin
	if lift.plan.kind == "chair":
		inside = car * Vector3(Cars.PLACE.chair.x, Cars.FLOOR, -0.72)
	_path = [inside]
	_rider.boarded.emit()


## Turns around in front of the seat, or simply stands in the cabin.
func _take_seat(delta: float) -> void:
	var lift := _rider.lift
	var ahead := lift.track.turn_at(lift.moment_of(lift.car))
	_look_to(ahead, 9.0, delta)
	if absf(wrapf(ahead - _rider.heading, -PI, PI)) > 0.25:
		return
	step = Step.RIDE
	_from = _rider.position
	_rider.state = Rider.State.RIDE
	if lift.plan.kind == "cabin":
		_down = 1.0
		lift.depart()


func ride(delta: float) -> void:
	var lift := _rider.lift
	if _down < 1.0:
		_down = minf(_down + delta / SIT_TIME, 1.0)
		if _down >= 1.0:
			lift.depart()
	var seat := lift.seat()
	var place := _between(seat.origin)
	_rider.velocity = ((place - _rider.position) / delta).limit_length(60.0)
	_rider.position = place
	_look_to(lift.track.turn_at(lift.moment_of(lift.car)), 10.0, delta)
	_rider.up = seat.basis.y
	_rider.bank = 0.0
	lift.hurry = _rider.tucked
	if _rider.wants_to_jump() and _down >= 1.0 and not lift.stop_here():
		_rider.hop_off()


## Where the player is drawn: always exactly in the car, as the car is drawn.
func shown_place() -> Vector3:
	return _between(_rider.lift.seat(true).origin)


func _between(seat: Vector3) -> Vector3:
	return seat if _down >= 1.0 else _from.lerp(seat, smoothstep(0.0, 1.0, _down))


## The car has stopped at a platform.
func get_out() -> void:
	var lift := _rider.lift
	var car := lift.car_transform(lift.car)
	step = Step.GET_OUT
	_rider.state = Rider.State.WAIT
	_rider.velocity = Vector3.ZERO
	_path = []
	if lift.plan.kind == "chair":
		_path.append(car * Vector3(Cars.PLACE.chair.x, Cars.FLOOR, -1.0))
		_path.append(car * Vector3(2.6, Cars.FLOOR, -1.6))
	_path.append(car * Vector3(PLATFORM - Track.LANE + 0.6, Cars.FLOOR, 0.0))


## Out of the way of the car.
func _is_clear() -> bool:
	var lift := _rider.lift
	var p := lift.car_transform(lift.car).affine_inverse() * _rider.position
	return p.x > PLATFORM - Track.LANE - 0.6


func _leave() -> void:
	var lift := _rider.lift
	if step == Step.GET_OUT:
		lift.release()
	_rider.lift = null
	forget()
	_rider.state = Rider.State.WALK
