class_name Stride
## How people walk and run, as plain arithmetic: where every part of the body is at each moment of
## two steps. The player's feet are then put down on the real ground (see Gait), the crowd uses
## pose() as it is.
##
## phase runs from 0 to 1 in two steps: the left heel comes down at 0, the right one at 0.5.
## speed is in metres per second for people of the size of this game. steep: metres up per metre
## ahead, negative downhill.

const WALKS := 2.1  # up to here one foot is always on the ground
const RUNS := 3.7  # from here on there are moments when none is
## From the middle of a sole, in the figure's own metres.
const HEEL := Vector3(0.0, 0.0, 0.12)
const BALL := Vector3(0.0, 0.0, -0.10)
const ANKLE := Vector3(0.0, 0.07, 0.055)
const LONGEST := 0.808  # a leg that still has a little bend left
const UPPER_ARM := 0.2465
const FOREARM := 0.2416


## 0 walking, 1 running.
static func running(speed: float) -> float:
	return smoothstep(WALKS, RUNS, speed)


## How often both feet have stepped, per second. Steps get longer with speed more than quicker, and
## shorter uphill.
static func rate(speed: float, steep := 0.0) -> float:
	var steps := lerpf(1.35 + 0.50 * speed, 2.35 + 0.09 * speed, running(speed))
	return steps * 0.5 * (1.0 + clampf(absf(steep), 0.0, 1.0) * 0.45)


## The part of the time that a foot stays on the ground.
static func share(speed: float, of_rate: float) -> float:
	var short := clampf((0.95 + 0.04 * speed) * of_rate / maxf(speed, 0.5), 0.22, 0.55)
	return lerpf(0.63 - 0.02 * speed, short, running(speed))


## How far ahead of the hips a foot comes down, as a part of the way it then travels back.
static func reach(speed: float) -> float:
	return lerpf(0.47, 0.40, running(speed))


## How far the toes point up when the heel comes down, in radians.
static func strike(speed: float) -> float:
	return lerpf(0.34, 0.08, running(speed)) * smoothstep(0.0, 1.2, speed)


## The same all the time while the foot is on the ground. u: 0 just come down, 1 pushing off.
static func roll(u: float, speed: float) -> float:
	var run := running(speed)
	var toes := strike(speed) * (1.0 - smoothstep(0.0, lerpf(0.17, 0.12, run), u))
	var heel := lerpf(0.92, 1.0, run) * smoothstep(0.0, 1.2, speed)
	return toes - heel * _late(u, lerpf(0.55, 0.42, run))


## The same in the air. t: 0 pushed off, 1 about to come down. from: how it left the ground.
static func roll_in_air(t: float, speed: float, from: float) -> float:
	var back := lerpf(0.10, 0.75, running(speed))  # the sole of a runner looks backwards
	return lerpf(from, strike(speed), smoothstep(0.0, 0.88, t)) - back * _bump(t)


## How high the ankle comes above a straight way from one print to the next.
static func lift(t: float, speed: float) -> float:
	var run := running(speed)
	return _bump(t) * lerpf(0.045 + 0.02 * speed, 0.17 + 0.030 * speed, run)


## How far along that way it is.
static func along(t: float) -> float:
	return smoothstep(0.0, 1.0, t)


## A sole that has rolled over the heel (toes up) or over the ball of the foot (toes down), as seen
## from where it stood flat.
static func rolled(pitch: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, pitch)
	var pivot := HEEL if pitch > 0.0 else BALL
	return Transform3D(turn, pivot - turn * pivot)


## Hips and back. Feet have to be in their places already.
static func set_trunk(f: Figure, phase: float, speed: float, steep := 0.0) -> void:
	var run := running(speed)
	var much := smoothstep(0.0, 1.2, speed)
	var a := phase * TAU
	var up := maxf(steep, 0.0)
	var down := maxf(-steep, 0.0)
	# Walking, the hips swing over the standing leg like a pendulum on its head. Running, they are
	# lowest there and highest in the air.
	var half := share(speed, rate(speed)) * 0.5
	var vault := cos(2.0 * a - TAU * 0.60) * 0.020
	var bounce := -cos(2.0 * a - 2.0 * TAU * half) * 0.036
	var high := lerpf(0.912, 0.905, run) + lerpf(vault, bounce, run) * much
	high -= up * 0.05 + down * 0.07
	var over := -sin(a - 0.3) * lerpf(0.024, 0.012, run) * much
	var lean := lerpf(0.05, 0.10 + 0.017 * speed, run) * much + up * 0.55 - down * 0.22
	var turn := cos(a) * lerpf(0.10, 0.15, run) * much
	var tip := sin(a - 0.25) * lerpf(0.055, 0.065, run) * much
	f.hips = Transform3D(
		(
			Basis(Vector3.UP, -turn)
			* Basis(Vector3.BACK, -tip)
			* Basis(Vector3.RIGHT, -lean * 0.40 - 0.03)
		),
		Vector3(over, high, lean * 0.10)
	)
	# The shoulders turn against the hips and stay level, so the head hardly moves.
	f.bend = Vector3(lean * 0.60, turn * lerpf(2.0, 2.3, run), tip * 1.15)
	f.look = Basis(Vector3.RIGHT, -0.05)


## An arm that swings from the shoulder against the leg on its side.
static func set_arm(f: Figure, i: int, phase: float, speed: float) -> void:
	var run := running(speed)
	var much := smoothstep(0.0, 1.2, speed)
	var side := -1.0 if i == 0 else 1.0
	var beat := cos(phase * TAU) * side * much  # 1: this arm is in front
	var late := cos(phase * TAU - 0.35) * side * much
	var swing := lerpf(0.04, -0.06, run) + beat * lerpf(0.40, 0.56 + 0.02 * speed, run)
	var bent := lerpf(0.26, 1.50, run) + late * lerpf(0.16, 0.36, run)
	hang_arm(f, i, swing, bent, lerpf(0.17, 0.24, run), lerpf(0.02, 0.30, run))


## Puts a hand where an arm would end. ahead: how far the upper arm swings forward. bent: the
## elbow. out: away from the body. across: how much the forearm points inwards. All in radians.
static func hang_arm(
	f: Figure, i: int, ahead: float, bent: float, out: float, across: float
) -> void:
	var side := -1.0 if i == 0 else 1.0
	var s := Figure.LEFT if i == 0 else Figure.RIGHT
	var chest := f.bones[Figure.CHEST]
	var shoulder := chest * (Figure.rest[s + Figure.ARM] - Figure.rest[Figure.CHEST])
	var facing := chest.basis.z
	var turn := Basis(Vector3.UP, atan2(facing.x, facing.z))
	var upper := turn * Basis(Vector3.BACK, side * out) * Basis(Vector3.RIGHT, ahead)
	var lower := upper * Basis(Vector3.UP, side * across) * Basis(Vector3.RIGHT, bent)
	var elbow := shoulder - upper.y * UPPER_ARM
	f.hands[i] = elbow - lower.y * FOREARM
	f.elbows[i] = (elbow - (shoulder + f.hands[i]) * 0.5).normalized()
	# A stick in the fist points back and down.
	f.poles[i] = lower * Vector3(0.0, 0.30, 1.0)


## Lets the hips down until every leg reaches its foot. free: 1 for a foot in the air, 0 for one
## that carries.
static func settle(f: Figure, free: PackedFloat32Array) -> void:
	var high := f.hips.origin.y
	for i in 2:
		var s := Figure.LEFT if i == 0 else Figure.RIGHT
		var joint := f.hips.basis * (Figure.rest[s + Figure.THIGH] - Figure.rest[Figure.HIPS])
		var ankle := f.feet[i] * ANKLE
		var away := Vector2(
			f.hips.origin.x + joint.x - ankle.x, f.hips.origin.z + joint.z - ankle.z
		)
		var room := sqrt(maxf(LONGEST * LONGEST - away.length_squared(), 0.04))
		high = soft_least(high, ankle.y + room - joint.y + free[i] * 0.30, 0.03)
	f.hips.origin.y = high


## The smaller of two numbers, without a corner where they are equal.
static func soft_least(a: float, b: float, soft: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0)
	return lerpf(b, a, h) - soft * h * (1.0 - h)


## The whole body at one moment, on even or evenly sloping ground, without skis or poles.
static func pose(f: Figure, phase: float, speed: float, steep := 0.0) -> void:
	var beat := rate(speed, steep)
	var stays := share(speed, beat)
	var travel := speed / beat * stays / People.SIZE
	var free := PackedFloat32Array([0.0, 0.0])
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var p := fposmod(phase + 0.5 * i, 1.0)
		var x := side * lerpf(0.095, 0.060, running(speed))
		var ahead := travel * reach(speed)
		var tilt := Basis(Vector3.RIGHT, atan(steep)) * Basis(Vector3.UP, -side * 0.10)
		if p < stays:
			var z := travel * p / stays - ahead
			var flat := Transform3D(tilt, Vector3(x, -z * steep, z))
			f.feet[i] = flat * rolled(roll(p / stays, speed))
		else:
			var t := (p - stays) / (1.0 - stays)
			# Seen from the moving body, the prints slide back.
			var gone := speed / beat * (1.0 - stays) / People.SIZE
			var from := travel - ahead + gone * t
			var to := -ahead - gone * (1.0 - t)
			var last := Transform3D(tilt, Vector3(x, -from * steep, from))
			var next := Transform3D(tilt, Vector3(x, -to * steep, to))
			f.feet[i] = swing(last, roll(1.0, speed), next, t, speed)
			free[i] = in_air(t)
	set_trunk(f, phase, speed, steep)
	settle(f, free)
	f.solve_trunk()
	for i in 2:
		set_arm(f, i, phase, speed)
	f.solve_limbs()


## A foot on its way from one flat print to the next. pitch: how it left the ground.
## more: how much higher than usual. size: of the person.
static func swing(
	from: Transform3D,
	pitch: float,
	to: Transform3D,
	t: float,
	speed: float,
	more := 0.0,
	size := 1.0
) -> Transform3D:
	var a := from * (rolled(pitch) * ANKLE * size)
	var b := to * (rolled(strike(speed)) * ANKLE * size)
	var at := a.lerp(b, along(t))
	at.y += (lift(t, speed) + _bump(t) * more) * size
	var turn := from.basis.slerp(to.basis, along(t))
	turn *= Basis(Vector3.RIGHT, roll_in_air(t, speed, pitch))
	return Transform3D(turn, at - turn * ANKLE * size)


## How little a leg carries on its way through the air.
static func in_air(t: float) -> float:
	return smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.65, 1.0, t))


## Up and down again, softly at both ends, highest a little before the middle.
static func _bump(t: float) -> float:
	var left := 1.0 - t
	return 28.9 * t * t * left * left * left


static func _late(u: float, from: float) -> float:
	return smoothstep(0.0, 1.0, (u - from) / (1.0 - from) * 0.5) * 2.0 if u > from else 0.0
