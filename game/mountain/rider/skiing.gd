class_name Skiing
extends RefCounted
## How skis run over snow: gravity pulls them down the slope, edges turn sideways speed into forward
## speed, and snow and air hold them back.

const FASTEST := 34.0
const DRAG := 0.0092  # of the air, on the snow as well as in a jump
const DRAG_TUCKED := 0.0042
const CARVE := 29.0  # metres per second squared: how hard the edges can turn you
const CARVE_DRIFT := 46.0
const TURN_FASTEST := 3.8  # radians per second, when slow
const PUSH_SPEED := 8.5  # pushing with the poles

var turning := 0.0  # radians per second

var rider: Rider
var land: Land

var _drift_time := 0.0


func _init(of: Rider) -> void:
	rider = of
	land = of.land


## One step over the snow. steer: where to, flat, up to 1 long. deck: what the rider stands on, or
## null for snow.
func step(delta: float, steer: Vector3, deck: Land.Deck) -> void:
	var at := rider.position
	var form := land.round_at(at.x, at.z)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized() if deck == null else Vector3.UP
	rider._lean(ground, 12.0, delta)
	var cover := land.cover_at(at.x, at.z)
	var pull := Vector3.DOWN * Rider.GRAVITY
	pull -= ground * pull.dot(ground)
	rider.velocity += pull * delta

	var ahead := rider.forward()
	ahead = (ahead - ground * ahead.dot(ground)).normalized()
	var side := ahead.cross(ground).normalized()
	var fast := rider.velocity.dot(ahead)
	var slip := rider.velocity.dot(side)
	rider.drifting = Input.is_action_pressed("trick") and absf(fast) > 5.0
	var off := _choose_turn(fast, pull, steer, delta)
	rider.heading += turning * delta
	# Lean as far as the turn needs.
	var lies := clampf(-turning * maxf(fast, 0.0) / CARVE * 1.15, -1.0, 1.0)
	rider.bank = lerpf(rider.bank, lies, 1.0 - exp(-9.0 * delta))

	# Edges: sideways speed is turned into forward speed, less so in a drift or on ice.
	var grip := 1.5 if rider.drifting else lerpf(6.5, 1.8, cover.b)
	var kept := slip * exp(-grip * delta)
	# Turning keeps most of the energy; a drift scrubs more of it off.
	var saved := (slip * slip - kept * kept) * (0.60 if rider.drifting else 0.90)
	fast = (1.0 if fast >= 0.0 else -1.0) * sqrt(fast * fast + saved)
	slip = kept
	# Snow and air slow you down, stone much more.
	var rub := lerpf(0.085, 0.040, cover.g)
	rub = lerpf(lerpf(rub, 0.22, cover.r), 0.015, cover.b)
	var drag := DRAG_TUCKED if rider.tucked else DRAG
	fast = move_toward(
		fast, 0.0, (rub * Rider.GRAVITY + 15.0 * float(rider.braking) + drag * fast * fast) * delta
	)
	# On the flat, push with the poles.
	var push := steer.length()
	var uphill := -pull.dot(ahead) / Rider.GRAVITY
	rider.is_pushing = push > 0.3 and absf(off) < 1.2 and fast < PUSH_SPEED and uphill > -0.08
	if rider.is_pushing and uphill < 0.13:
		fast += 7.5 * push * (1.0 - fast / PUSH_SPEED * 0.6) * delta
		fast += uphill * Rider.GRAVITY * delta
	# Standing still on a slope: edges hold you.
	if push < 0.15 and absf(fast) < 0.9 and absf(slip) < 0.9:
		fast = 0.0
		slip = 0.0
	rider.skid = side * slip
	rider.velocity = (ahead * fast + side * slip).limit_length(FASTEST)
	rider.position += rider.velocity * delta
	_count_drift(slip, off, delta)


## Slow and wanting to go uphill, or on a deck: carry on by foot.
func is_over(steer: Vector3, deck: Land.Deck) -> bool:
	if rider.speed() >= 2.6:
		return false
	var push := steer.length()
	var rise := 0.0
	if push > 0.3:
		var form := land.round_at(rider.position.x, rider.position.z)
		rise = (form.y * steer.x + form.z * steer.z) / push
	return rise > 0.09 or deck != null


## How the skis turn, eased so that they draw curves and never corners. Returns how far the skier
## wants to turn altogether.
func _choose_turn(fast: float, pull: Vector3, steer: Vector3, delta: float) -> float:
	var push := steer.length()
	var off := 0.0
	var want := 0.0
	var hard := CARVE_DRIFT if rider.drifting else CARVE
	var most := minf(TURN_FASTEST, hard / maxf(absf(fast), 1.0))
	if push > 0.15:
		off = wrapf(atan2(-steer.x, -steer.z) - rider.heading, -PI, PI)
		want = clampf(off * 3.4, -most, most) * minf(push * 1.15, 1.0)
		rider.braking = absf(off) > 2.2 and fast > 2.5  # pulling back: hockey stop
	elif fast > 4.0 and pull.length() > 1.0:
		# Hands off: the skis find their own way down.
		off = wrapf(atan2(-pull.x, -pull.z) - rider.heading, -PI, PI)
		want = clampf(off * 0.6, -0.5, 0.5) if absf(off) < 2.0 else 0.0
	if fast > 6.0 and absf(off) < 1.3:
		want = clampf(want + _look_out() * most, -most, most)
	turning = lerpf(turning, want, 1.0 - exp(-(11.0 if rider.drifting else 8.5) * delta))
	return off if push > 0.15 else 0.0


## A tree straight ahead? Then the skis turn a little aside, -1 to the right, 1 to the left.
func _look_out() -> float:
	var velocity := rider.velocity
	var way := velocity.normalized()
	for t: float in [0.28, 0.55]:
		var at := rider.position + velocity * t
		var thing := land.touching(at, 1.5)
		if thing.z > 0.0:
			var to := Vector3(thing.x - rider.position.x, 0.0, thing.y - rider.position.z)
			var aside := way.cross(to).y  # positive when it stands to the left
			return (-0.55 if aside > 0.0 else 0.55) * (1.0 - t * 0.7)
	return 0.0


func _count_drift(slip: float, off: float, delta: float) -> void:
	if rider.drifting and absf(slip) + absf(off) * 4.0 > 1.4:
		_drift_time += delta
		rider.combo.hold()
		if _drift_time > 0.7:
			_drift_time = -0.9
			rider.combo.add("Powder Drift", 120)
	else:
		_drift_time = minf(_drift_time, 0.0) if rider.drifting else 0.0
