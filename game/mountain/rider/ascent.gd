class_name Ascent
extends RefCounted
## Moving on a wall: up, down and sideways with the face to it, leaps to holds further away, over
## the edge at the top, and away from the wall with a jump. How that looks is in Climbing.

enum Mode { NONE, WALL, TOP }

const GRABS := 1.25  # metres up per metre ahead (51 degrees): steeper than that needs hands
const LETS_GO := 0.95
const PACE := 1.8  # metres per second along the wall
const HURRY := 3.0
const LEAP_TIME := 0.52
const LEAP := 5.6
const EDGE := 0.62  # flatter than this is a place to stand on
const SLIP_TIME := 0.42

var rider: Rider
var land: Land

var mode := Mode.NONE
var into := Vector3.FORWARD  # towards the wall, level
var out := Vector3.BACK  # away from it, square to the surface
var angle := 0.0  # of the wall, in radians: a right angle is upright
var creep := Vector2.ZERO  # to the right and up along the wall, metres per second
var wants := Vector2.ZERO  # the same as asked for, up to 1 long
var hurries := false
var leap := 0.0  # seconds left in the air between two holds
var slip := 0.0  # seconds left sliding down a bit
var is_icy := false  # climbing with axes in ice and hard snow instead of hands on rock
## Over the edge: 0 hands on it, 1 standing. And the place to stand.
var rises := 0.0
var brink := Vector3.ZERO

var _rock := 0.0
var _leap_way := Vector2.ZERO
var _leap_rest := 0.0
var _from := Vector3.ZERO
var _rise_time := 1.0
var _looked := 0
var _lost := 0.0  # seconds without anything to hold on to
var _side := 0
var _around: Array[float] = [0.0, 0.0, 0.0, 0.0]  # how far the wall stands out there
var _until_slip := 9.0
var _chance := RandomNumberGenerator.new()


func _init(of: Rider) -> void:
	rider = of
	land = of.land


## Is it time to hold on? way: where the rider wants to go, flat, or zero.
func can_grab(form: Vector3, way: Vector3) -> bool:
	var rise := Vector2(form.y, form.z).length()
	return rise > GRABS and (way == Vector3.ZERO or form.y * way.x + form.z * way.z > rise * 0.1)


## Walked against something steep? Then hold on to it. Returns whether that has happened.
func meets_wall(way: Vector3, far := 0.9) -> bool:
	var from := rider.position + Vector3.UP * 1.25
	if Holds.meet(land, from, way, far) == INF:
		return false
	var steep := Holds.facing.y < 0.62 and Holds.facing.dot(way) < -0.35
	return steep and grab(way, far + 1.0)


## Take hold of the wall in this direction. Returns false when there is none within reach.
func grab(way: Vector3, far := 3.0) -> bool:
	var from := rider.position + Vector3.UP * 0.9 - way * 0.8
	var deep := Holds.meet(land, from, way, far + 0.8)
	if deep == INF or deep < 0.05 or Holds.facing.y > 0.75:
		return false
	mode = Mode.WALL
	out = Holds.facing
	into = Vector3(-out.x, 0.0, -out.z).normalized()
	_rock = 1.0 if Holds.is_cliff else land.cover_at(from.x, from.z).r
	is_icy = _rock < 0.5
	var there := from + way * deep
	there -= _along() * ((there.y - rider.position.y) / _along().y)
	rider._slide(there - rider.position)
	rider.position = there
	creep = Vector2.ZERO
	leap = 0.0
	slip = 0.0
	_leap_rest = 0.2
	_lost = 0.0
	return true


func let_go() -> void:
	mode = Mode.NONE
	creep = Vector2.ZERO


## Up along the wall.
func _along() -> Vector3:
	return (Vector3.UP - out * out.y).normalized()


func step(delta: float) -> void:
	if mode == Mode.TOP:
		_get_up(delta)
		return
	_ask()
	_choose_pace(delta)
	var aside := into.cross(Vector3.UP)
	var before := rider.position
	rider.position += (aside * creep.x + _along() * creep.y) * delta
	_feel_the_wall(aside, delta)
	rider.velocity = (rider.position - before) / delta
	rider.heading = lerp_angle(rider.heading, atan2(-into.x, -into.z), 1.0 - exp(-10.0 * delta))
	# People hang a little further out than the wall leans.
	angle = acos(clampf(out.y, 0.0, 1.0))
	var leans := lerpf(angle, PI * 0.5, 0.22)
	rider._lean(into * cos(leans) + Vector3.UP * sin(leans), 9.0, delta)
	if rider._jump_wish > 0.0 and _leap_rest <= 0.0:
		_jump_from_wall()
	elif _lost > 0.3 or land.deck_at(rider.position) != null:
		let_go()
	elif tan(angle) < LETS_GO and leap <= 0.0:
		let_go()
		rider.afoot.walk_on(0.3)
	elif creep.y > 0.3 and slip <= 0.0:
		_look_for_the_edge()
	elif creep.y < -0.3 and _is_at_the_foot():
		let_go()
		rider.afoot.walk_on(0.6)


## Stay on the wall as it is drawn, and learn which way it leans: two looks at it in every step.
func _feel_the_wall(aside: Vector3, delta: float) -> void:
	const ROOM := 1.6
	var middle := rider.position + _along() * 0.9
	var far := Holds.meet(land, middle + out * ROOM, -out, ROOM + 2.4)
	if far == INF:
		_lost += delta
		return
	_lost = 0.0
	_touch_stone(middle, delta)
	var off := ROOM - far
	rider.position += out * off * (1.0 - exp(-14.0 * delta))
	# Around the chest: above, below, left and right in turns.
	_side = (_side + 1) % 4
	var way: Vector3 = [_along(), -_along(), aside, -aside][_side] * 0.8
	var there := Holds.meet(land, middle + way + out * ROOM, -out, ROOM + 2.4)
	if there == INF:
		return
	_around[_side] = clampf(ROOM - there - off, -0.9, 0.9)
	var tips := (_around[0] - _around[1]) / 1.6
	var turns := (_around[2] - _around[3]) / 1.6
	var faces := (out - _along() * tips - aside * turns).normalized()
	faces.y = clampf(faces.y, 0.0, 0.9)
	out = out.lerp(faces.normalized(), 1.0 - exp(-4.0 * delta)).normalized()
	into = Vector3(-out.x, 0.0, -out.z).normalized()


## The stick, seen from the wall: up is up as long as the view is more or less behind.
func _ask() -> void:
	var facing := atan2(-into.x, -into.z)
	var off := wrapf(rider.view_yaw - facing, -PI, PI)
	off *= smoothstep(0.8, 1.6, absf(off))
	wants = Vector2(rider._stick.x, -rider._stick.y).rotated(off).limit_length(1.0)


func _choose_pace(delta: float) -> void:
	hurries = rider.tucked
	_leap_rest -= delta
	if leap > 0.0:
		leap = maxf(leap - delta, 0.0)
		creep = _leap_way * LEAP * sin(sqrt(1.0 - leap / LEAP_TIME) * PI) * 1.35
		if leap == 0.0:
			_leap_rest = 0.22
		return
	var want := wants * (HURRY if hurries else PACE) * Vector2(0.85, 1.0)
	if want.y < 0.0:
		want.y *= 1.15
	if is_icy and want.y > 0.5 and slip <= 0.0:
		_until_slip -= delta
		if _until_slip < 0.0:
			_until_slip = _chance.randf_range(9.0, 22.0)
			slip = SLIP_TIME
	if slip > 0.0:
		slip -= delta
		want = Vector2(0.0, -2.6 * smoothstep(0.0, 0.25, slip))
	creep = creep.lerp(want, 1.0 - exp(-(20.0 if slip > 0.0 else 7.0) * delta))
	if want == Vector2.ZERO and creep.length() < 0.05:
		creep = Vector2.ZERO


## Rock under the hands or snow and ice under the axes? Little patches do not count.
func _touch_stone(at: Vector3, delta: float) -> void:
	var stone := 1.0 if Holds.is_cliff else land.cover_at(at.x, at.z).r
	_rock = move_toward(_rock, stone, delta * 1.6)
	is_icy = _rock < (0.65 if is_icy else 0.35)


func _jump_from_wall() -> void:
	rider._jump_wish = 0.0
	if wants.y > 0.3 or absf(wants.x) > 0.5:
		leap = LEAP_TIME
		_leap_way = wants.normalized() * Vector2(0.8, 1.0)
		rider.leapt.emit()
		return
	# Away from it, already turned round for the wing.
	mode = Mode.NONE
	creep = Vector2.ZERO
	rider.velocity = -into * 5.6
	rider.position -= into * 0.5
	rider._face(-into)
	rider._jump(4.4)


## Nearly at the top? Then the hands go onto the edge and the body follows.
func _look_for_the_edge() -> void:
	const HIGH := 2.5
	_looked = (_looked + 1) % 4
	if _looked != 0:
		return
	var free := Holds.meet(land, rider.position + Vector3.UP * HIGH - into * 0.8, into, 3.0)
	if free < 2.7:
		return
	var there := rider.position + into * 1.3 + Vector3.UP * HIGH
	var down := Holds.meet(land, there, Vector3.DOWN, HIGH)
	var flat := Holds.facing.y
	if down == INF or down < 0.1 or flat < 0.80:
		return
	mode = Mode.TOP
	rises = 0.0
	leap = 0.0
	brink = there + Vector3.DOWN * down
	_from = rider.position
	_rise_time = 0.85 + 0.12 * _from.distance_to(brink)


## Level ground right under the feet.
func _is_at_the_foot() -> bool:
	var from := rider.position - into * 0.55 + Vector3.UP * 0.5
	var down := Holds.meet(land, from, Vector3.DOWN, 0.95)
	return down < INF and Holds.facing.y > 0.80


func _get_up(delta: float) -> void:
	rises = minf(rises + delta / _rise_time, 1.0)
	var before := rider.position
	var way := brink - _from
	rider.position = _from + way * smoothstep(0.30, 1.0, rises)
	rider.position.y = _from.y + way.y * smoothstep(0.0, 0.80, rises)
	rider.velocity = (rider.position - before) / delta
	rider._lean(Vector3.UP, 7.0, delta)
	if rises >= 1.0:
		mode = Mode.NONE
		rider.afoot.walk_on(0.7)
		rider.velocity = into * (2.0 if wants.y > 0.3 else 0.0)
