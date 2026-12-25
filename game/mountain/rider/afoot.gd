class_name Afoot
extends RefCounted
## How the rider gets about without skis: walking, running, and up with the hands where it is too
## steep for that.

const WALK_SPEED := 5.4
const RUN_SPEED := 8.6
const CLIMB_SPEED := 5.0  # along the slope
const TOO_STEEP := 0.85  # metres up per metre forward: from here on you use the hands

var rider: Rider
var land: Land

var _walked := 0.0  # seconds
var _downhill_time := 0.0
var _climb_rest := 0.0  # no skis for a moment after climbing


func _init(of: Rider) -> void:
	rider = of
	land = of.land


func step(delta: float) -> void:
	var steer := rider._steer
	var push := steer.length()
	_walked = _walked + delta if push > 0.7 and not rider.climbing else 0.0
	# Whoever keeps walking starts to run; the tuck button runs at once.
	var pace := lerpf(WALK_SPEED, RUN_SPEED, smoothstep(0.7, 2.2, _walked))
	var want := steer * (RUN_SPEED if rider.tucked else pace)
	rider.climbing = false
	var form := land.round_at(rider.position.x, rider.position.z)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized()
	var deck := land.deck_at(rider.position)
	if push > 0.1 and deck == null and land.is_ice(rider.position):
		rider._start_skating()
		return
	if push > 0.1 and deck == null:
		var dir := steer / push
		var rise := form.y * dir.x + form.z * dir.z  # metres up per metre forward
		if rise > 0.0:
			want *= lerpf(1.0, 0.62, clampf(rise / 0.8, 0.0, 1.0))
		if rise > TOO_STEEP:
			rider.climbing = true
			_climb_rest = 0.5
			want = dir * push * CLIMB_SPEED / sqrt(1.0 + rise * rise)
			want *= 1.35 if rider.tucked else 1.0
		_climb_rest -= delta
		var skiable := rise < -0.10 and _climb_rest <= 0.0
		_downhill_time = _downhill_time + delta if skiable else 0.0
		if _downhill_time > 0.12:
			_downhill_time = 0.0
			rider._start_skiing(dir)
			return
	elif deck == null and ground.y < 0.55:
		rider.climbing = true  # hold on to the rock
	if push > 0.1:
		var off := wrapf(atan2(-steer.x, -steer.z) - rider.heading, -PI, PI)
		rider.heading += off * (1.0 - exp(-12.0 * delta))
	var flat := Vector3(rider.velocity.x, 0.0, rider.velocity.z)
	flat = flat.lerp(want, 1.0 - exp(-(11.0 if push > 0.1 else 13.0) * delta))
	if push <= 0.1 and flat.length() < 0.15:
		flat = Vector3.ZERO
	rider.velocity = flat
	rider.position += flat * delta
	rider.bank = 0.0
	rider.drifting = false
	rider._stay_between_rails()
	if _goes_over_an_edge():
		rider._leave_ground()
		return
	rider._stand_on(land.floor_at(rider.position))
	rider._lean(Vector3.UP.lerp(ground, 0.75 if rider.climbing else 0.12), 9.0, delta)
	if rider._jump_wish > 0.0:
		rider._jump(Rider.JUMP * 0.85)


## Over an edge, not just down a slope.
func _goes_over_an_edge() -> bool:
	var at := rider.position
	if Vector2(rider.velocity.x, rider.velocity.z).length() < 2.0:
		return false
	var next := at + rider.velocity * 0.35
	return at.y - land.floor_at(next) > 2.4 and at.y - land.floor_at(at) > 0.02
