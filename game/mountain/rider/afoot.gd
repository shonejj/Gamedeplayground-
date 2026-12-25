class_name Afoot
extends RefCounted
## How the rider gets about without skis: walking, running, and up with the hands where it is too
## steep for that.

const STROLL := 2.3  # metres per second, with the stick pushed half way
const WALK_SPEED := 5.2  # a light run, or this world would be too wide
const RUN_SPEED := 8.4
const CRAWL_SPEED := 3.6  # along the slope, on hands and feet
const RUSH := 5.0  # metres per second upwards that no legs can do
const HAUL := 3.0  # what they do instead, where there is nothing to hold on to
const TOO_STEEP := 0.80  # metres up per metre forward: from here on the hands help

var rider: Rider
var land: Land
var ascent: Ascent

var steep := 0.0  # metres up per metre ahead
var softness := 0.0  # 1 in deep snow, where boots sink in
var is_new := false  # put down somewhere else: the feet start again there

var _walked := 0.0  # seconds
var _downhill_time := 0.0
var _among_rocks := false
var _floor := Vector3.UP  # which way the ground faces there
var _no_grab := 0.0
var _climb_rest := 0.0  # no skis for a moment after climbing
var _upward := 0.0  # how fast the ground rises under somebody who keeps going


func _init(of: Rider) -> void:
	rider = of
	land = of.land
	ascent = Ascent.new(of)


func step(delta: float) -> void:
	var steer := rider._steer
	var push := steer.length()
	if ascent.mode != Ascent.Mode.NONE:
		ascent.step(delta)
		rider.climbing = rider.state == Rider.State.WALK
		_climb_rest = 0.6
		_walked = 0.0
		return
	_walked = _walked + delta if push > 0.7 and not rider.climbing else 0.0
	var want := steer.normalized() * _pace(push)
	rider.climbing = false
	var deck := land.deck_at(rider.position)
	_among_rocks = deck == null and Holds.is_near(rider.position)
	var form := land.round_at(rider.position.x, rider.position.z)
	form = Vector3(form.x, -_floor.x / _floor.y, -_floor.z / _floor.y) if _among_rocks else form
	_feel_the_ground(form, deck != null, delta)
	if push > 0.1 and deck == null and land.is_ice(rider.position):
		rider._start_skating()
		return
	_no_grab -= delta
	if deck == null and _no_grab <= 0.0 and ascent.can_grab(form, steer.normalized()):
		if ascent.grab(Vector3(form.y, 0.0, form.z).normalized()):
			return
	if push > 0.1 and deck == null:
		var dir := steer / push
		if _among_rocks and ascent.meets_wall(dir):
			return
		var rise := form.y * dir.x + form.z * dir.z  # metres up per metre forward
		if rise > 0.0:
			want *= lerpf(1.0, 0.55, clampf(rise / TOO_STEEP, 0.0, 1.0))
		if rise > TOO_STEEP:
			rider.climbing = true
			_climb_rest = 0.5
			want = dir * minf(push * 1.4, 1.0) * CRAWL_SPEED / sqrt(1.0 + rise * rise)
			want *= 1.3 if rider.tucked else 1.0
		_climb_rest -= delta
		var skiable := rise < -0.10 and _climb_rest <= 0.0
		_downhill_time = _downhill_time + delta if skiable else 0.0
		if _downhill_time > 0.12:
			_downhill_time = 0.0
			rider._start_skiing(dir)
			return
	if push > 0.1:
		var off := wrapf(atan2(-steer.x, -steer.z) - rider.heading, -PI, PI)
		rider.heading += off * (1.0 - exp(-12.0 * delta))
	var flat := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	flat = flat.lerp(want, 1.0 - exp(-(8.0 if push > 0.1 else 10.0) * delta))
	if push <= 0.1 and flat.length() < 0.15:
		flat = Vector3.ZERO
	_go(flat, form, deck == null, delta)


func _go(flat: Vector3, form: Vector3, on_land: bool, delta: float) -> void:
	var start := rider.position
	rider.velocity = flat
	rider.position += flat * delta
	rider.bank = 0.0
	rider.drifting = false
	rider._stay_between_rails()
	var bottom := _find_floor(delta)
	var rises := (bottom - start.y) / delta if on_land else 0.0
	_upward = lerpf(_upward, clampf(rises, 0.0, 30.0), 1.0 - exp(-14.0 * delta))
	if _upward > RUSH and rises > HAUL:
		# Nobody runs up a wall: hold on to it, or go up slowly.
		rider.position = start
		_upward = 0.0 if ascent.grab(flat.normalized(), 1.6) else _upward
		if ascent.mode != Ascent.Mode.NONE:
			return
		rider.velocity = flat * HAUL / rises
		rider.position += rider.velocity * delta
		rider.climbing = true
		bottom = _find_floor(delta)
	if _goes_over_an_edge(bottom) or (_among_rocks and rider.position.y - bottom > 1.4):
		rider._leave_ground()
		return
	rider._stand_on(bottom)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized()
	rider._lean(Vector3.UP.lerp(ground, 0.0 if rider.climbing else 0.12), 9.0, delta)
	if rider._jump_wish > 0.0:
		rider._jump(Rider.JUMP * 0.85)


## How high the ground is here. Among cliffs that is what you see, and not the height data, which
## goes up in front of every wall like a ramp.
func _find_floor(delta: float) -> float:
	const UP := 1.1
	var usual := land.floor_at(rider.position)
	if not _among_rocks:
		_floor = Vector3.UP
		return usual
	var from := rider.position + Vector3.UP * UP
	var far := Holds.meet(land, from, Vector3.DOWN, UP + 3.0)
	if far == INF or far < 0.05:
		return usual
	var up := Holds.facing if Holds.facing.y > 0.1 else Vector3.UP
	_floor = _floor.lerp(up, 1.0 - exp(-10.0 * delta)).normalized()
	return from.y - far


## The same under a boot or a hand.
func floor_under(at: Vector3) -> float:
	if _among_rocks:
		var far := Holds.meet(land, at + Vector3.UP * 0.9, Vector3.DOWN, 2.6)
		if far < INF and far > 0.05:
			return at.y + 0.9 - far
		return at.y
	return land.floor_at(at + Vector3.UP * 0.8)


## Coming from a wall, onto its top or to its foot: do not reach for it again at once.
func walk_on(seconds: float) -> void:
	_no_grab = seconds
	_floor = Vector3.UP


## Whoever keeps going starts to run faster; the tuck button does so at once.
func _pace(push: float) -> float:
	var fast := lerpf(WALK_SPEED, RUN_SPEED, smoothstep(0.7, 2.4, _walked))
	if rider.tucked:
		fast = RUN_SPEED
	return lerpf(STROLL * minf(push * 1.8, 1.0), fast, smoothstep(0.55, 0.95, push))


func _feel_the_ground(form: Vector3, on_deck: bool, delta: float) -> void:
	var way := Vector3(rider.velocity.x, 0.0, rider.velocity.z).normalized()
	steep = 0.0 if on_deck else form.y * way.x + form.z * way.z
	var cover := land.cover_at(rider.position.x, rider.position.z)
	var firm := on_deck or cover.r > 0.4 or cover.b > 0.4 or cover.g > 0.5
	softness = move_toward(softness, 0.0 if firm else 1.0, delta * 4.0)


## Over an edge, not just down a slope.
func _goes_over_an_edge(bottom: float) -> bool:
	var at := rider.position
	if Vector2(rider.velocity.x, rider.velocity.z).length() < 2.0:
		return false
	var next := at + rider.velocity * 0.35
	return at.y - bottom > 0.02 and at.y - land.floor_at(next) > 2.4


## Coming out of the air onto a steep wall: whoever pushes towards it holds on.
func catches(steer: Vector3, hit: float) -> bool:
	if steer.length() < 0.3 or hit > 13.0:
		return false
	return ascent.meets_wall(steer.normalized(), 2.6)


## The floor under somebody in the air. Among cliffs it is the one you see: the height data rises
## like a ramp in front of every wall.
func floor_in_air(at: Vector3) -> float:
	var usual := rider._snow_at(at + Vector3.UP * 0.5)
	if at.y > usual + 30.0 or not Holds.is_near(at) or land.deck_at(at) != null:
		return usual
	var far := Holds.meet(land, at + Vector3.UP * 0.6, Vector3.DOWN, 60.0)
	return usual if far == INF else at.y + 0.6 - far


## Flew against a wall? Then hold on to it, or bounce off when it was too fast. Returns whether the
## flight is over.
func meets_wall_in_air(delta: float) -> bool:
	var flat := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	var speed := flat.length()
	if speed < 0.5 or not Holds.is_near(rider.position):
		return false
	var way := flat / speed
	var far := speed * delta + 0.6
	if Holds.meet(land, rider.position + Vector3.UP * 0.9, way, far) == INF:
		return false
	if Holds.facing.y > 0.62 or Holds.facing.dot(way) > -0.2:
		return false
	var out := Vector3(Holds.facing.x, 0.0, Holds.facing.z).normalized()
	if speed > 17.0:
		rider.bump(out, 0.0)
		return rider.state == Rider.State.FALL
	if not ascent.grab(-out, far + 0.5):
		return false
	rider.state = Rider.State.WALK
	rider.landed.emit(minf(speed, 6.0))
	return true


## Fell, flew off or took a lift.
func leave() -> void:
	is_new = true
	ascent.let_go()
