class_name Flight
extends RefCounted
## How a paraglider flies. Speed and height are two forms of the same thing: dive and you gather
## speed, let go and the wing swings up again and turns that speed back into height. Every movement
## is eased, so the flight has no corners.

const PULL := 10.0  # of the earth
const CALM := 13.5  # metres per second, the speed the wing finds by itself
const FAST := 19.0  # leaning forward
const SLOW := 8.5  # both brakes pulled
const DIVE := 31.0
const LEAN := 0.86  # radians, the steepest turn
const TURN := 1.55  # turns a little better than a real wing

var pace := CALM  # through the air
var climb := 0.0  # radians, how much the way points up
var lean := 0.0  # radians, positive to the right
var turning := 0.0  # radians per second, positive to the left

var _climbing := 0.0  # how fast the way tilts, radians per second
var _leaning := 0.0


## Take over the speed the rider has. The wing fills with a jerk upwards.
func begin(velocity: Vector3) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	pace = clampf(velocity.length(), SLOW, DIVE)
	climb = atan2(maxf(velocity.y, -flat * 0.8), maxf(flat, SLOW))
	lean = 0.0
	turning = 0.0
	_climbing = 0.0
	_leaning = 0.0


## stick: x to the side, y is -1 leaning forward and 1 braking. under: metres down to the ground.
## rises: how fast the ground below comes up, metres per second, because of its slope.
func step(delta: float, stick: Vector2, dives: bool, under: float, rises: float) -> void:
	var goal := CALM
	if dives:
		goal = DIVE
	elif stick.y < 0.0:
		goal = lerpf(CALM, FAST, -stick.y)
	else:
		goal = lerpf(CALM, SLOW, stick.y)

	# Lean into the turn like a pendulum with a damper.
	var want := clampf(stick.x, -1.0, 1.0) * LEAN
	_leaning += ((want - lean) * 26.0 - _leaning * 9.0) * delta
	lean += _leaning * delta
	turning = -PULL * tan(lean) / pace * TURN

	# The air holds you back: more when fast, and more when the wing has to work hard.
	var quick := pace / CALM
	var held := cos(lean) * cos(lean)
	var drag := PULL * (0.062 * quick * quick + 0.062 / (quick * quick * held))
	# Too fast: the nose comes up. Too slow: it goes down until the speed is right.
	var way := -asin(clampf(drag / PULL, 0.0, 0.7)) + (pace - goal) * 0.045
	way = clampf(way, -0.95, 0.62)
	if not dives and under < 9.0:
		# Close to the snow the wing is flared by itself, for a soft landing.
		var softest := asin(clampf((rises - 0.8 - under * 0.75) / pace, -0.9, 0.35))
		way = maxf(way, softest * smoothstep(9.0, 5.0, under) + way * smoothstep(5.0, 9.0, under))
	_climbing += ((way - climb) * 22.0 - _climbing * 9.4) * delta
	climb += _climbing * delta
	pace = clampf(pace - (PULL * sin(climb) + drag) * delta, 5.5, 36.0)


## Through the air, without wind. x: ahead, y: up.
func speed() -> Vector2:
	return Vector2(cos(climb), sin(climb)) * pace


## A push from behind.
func boost(more: float) -> void:
	pace = minf(pace + more, DIVE)
	climb = minf(climb + 0.12, 0.5)
