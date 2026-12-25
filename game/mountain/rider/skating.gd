class_name Skating
extends RefCounted
## How skates move over ice: next to nothing holds them back, they hardly ever slide sideways, and
## every bit of speed comes from a push with one leg after the other.

const PACE := 9.5  # metres per second
const SPRINT := 14.5
const PUSH := 6.4  # metres per second squared, on average, from standing
const GRIP := 7.5
const HOLD := 19.0  # metres per second squared: how hard an edge can turn you
const QUICKEST := 4.4  # radians per second
const WHIRL := 15.0  # radians per second in a pirouette

var turning := 0.0  # radians per second
## Counts the pushes. The right leg pushes from 0 to 1, the left one from 1 to 2, and so on.
var stroke := 0.0
var effort := 0.0  # 0 gliding along, 1 pushing as hard as possible
var is_braking := false
var whirl := 0.0  # radians per second, turning on the spot
var whirled := 0.0  # so far in this pirouette
var slip := Vector3.ZERO

var _aside := 1.0  # the way the last curve went, and the next pirouette turns


func begin() -> void:
	turning = 0.0
	effort = 0.0
	is_braking = false
	whirl = 0.0
	whirled = 0.0
	slip = Vector3.ZERO


## Returns the new velocity. steer: where to, flat, up to 1 long.
func step(
	delta: float, velocity: Vector3, heading: float, steer: Vector3, hurries: bool, whirls: bool
) -> Vector3:
	velocity.y = 0.0
	# Pulling back sets both blades across, and they stay there until you stand.
	var against := -steer.dot(velocity) / maxf(velocity.length(), 0.1)
	is_braking = velocity.length() > 0.6 and against > (0.0 if is_braking else 0.6)
	if whirls or absf(whirl) > 4.0:
		return _whirl(delta, velocity, steer, whirls)
	whirl = 0.0
	whirled = 0.0
	var ahead := Vector3(-sin(heading), 0.0, -cos(heading))
	var side := ahead.cross(Vector3.UP)
	var fast := velocity.dot(ahead)
	var drift := velocity.dot(side)
	var push := minf(steer.length(), 1.0)
	var off := 0.0
	var want := 0.0
	if push > 0.12 and not is_braking:
		off = wrapf(atan2(-steer.x, -steer.z) - heading, -PI, PI)
		var most := minf(QUICKEST, HOLD / maxf(absf(fast), 1.0))
		want = clampf(off * 4.2, -most, most) * minf(push * 1.2, 1.0)
	turning = lerpf(turning, want, 1.0 - exp(-10.0 * delta))
	if absf(turning) > 0.5:
		_aside = signf(turning)

	var kept := drift * exp(-GRIP * delta)
	fast = (1.0 if fast >= 0.0 else -1.0) * sqrt(fast * fast + (drift * drift - kept * kept) * 0.93)
	var top := SPRINT if hurries else PACE
	var pushes := push > 0.12 and not is_braking and absf(off) < 1.4 and fast < top
	effort = lerpf(effort, push if pushes else 0.0, 1.0 - exp(-5.0 * delta))
	if pushes:
		var beat := sin(stroke * PI)
		var room := 1.0 - maxf(fast, 0.0) / top * 0.72
		fast += PUSH * push * room * (0.45 + 1.1 * beat * beat) * (1.25 if hurries else 1.0) * delta
	if pushes or fposmod(stroke, 1.0) > 0.04:
		stroke += (1.25 + 0.55 * float(hurries)) * delta  # a push that has begun is finished
	var rub := 0.35 + 0.010 * fast * fast
	if push < 0.12:
		rub += 0.9  # nobody steers: the feet turn in a little
	if is_braking:
		rub += 11.0
	fast = move_toward(fast, 0.0, rub * delta)
	slip = side * kept
	return ahead * fast + slip


## Round and round on one foot, slowly losing way.
func _whirl(delta: float, velocity: Vector3, steer: Vector3, whirls: bool) -> Vector3:
	whirl = move_toward(
		whirl, _aside * WHIRL if whirls else 0.0, (22.0 if whirls else 34.0) * delta
	)
	whirled += absf(whirl) * delta
	turning = whirl
	effort = 0.0
	slip = Vector3.ZERO
	velocity *= exp(-0.9 * delta)
	return velocity + steer * 3.4 * delta
