class_name MovesScenes
## What people do in the small scenes (see Scenes) and when they notice the player, see Moves.
##
## A part in a scene takes People.PLAY seconds and starts again. Two people often have the same
## part, half of it apart: one tells while the other one listens.

const PULLER := 1.2  # figure metres from who sits in the snow to who helps
const LETS_GO := 0.60  # the moment when their hands part


## Puts the figure into the movement at t, 0 to 1. Returns false for names it does not know.
static func pose(move: String, f: Figure, t: float) -> bool:
	match move:
		"applaud":
			_applaud(f, t)
		"dodge":
			_dodge(f, t)
		"plough":
			_plough(f, t * TAU)
		"chat":
			_chat(f, t)
		"shoot":
			_shoot(f, t)
		"pose":
			_strike_poses(f, t)
		"build":
			_build(f, t)
		"snowball":
			_snowball(f, t)
		"helped":
			_helped(f, t)
		"helper":
			_helper(f, t)
		_:
			return false
	return true


## A smooth way through values at moments: moment, value, moment, value...
static func _key(t: float, keys: PackedFloat32Array) -> float:
	for i in range(2, keys.size(), 2):
		if t < keys[i]:
			return lerpf(keys[i - 1], keys[i + 1], smoothstep(keys[i - 2], keys[i], t))
	return keys[-1]


## 1 between two moments, softly at both ends.
static func _during(t: float, from: float, to: float, soft := 0.04) -> float:
	return smoothstep(from, from + soft, t) * (1.0 - smoothstep(to - soft, to, t))


static func _shift_weight(f: Figure, aside: float) -> void:
	f.hips.origin += Vector3(aside, -absf(aside) * 0.25, 0.0)
	f.hips.basis = Basis(Vector3.BACK, aside * 1.3) * f.hips.basis
	f.bend.z -= aside * 1.6


static func _hold(f: Figure, left: Vector3, right: Vector3) -> void:
	f.solve_trunk()
	var from := f.shoulders()
	f.hands = [from * left, from * right]
	f.solve_limbs()


static func _applaud(f: Figure, t: float) -> void:
	var apart := 0.02 + 0.13 * (0.5 - 0.5 * cos(t * TAU))
	f.hips.origin.y -= 0.02
	f.bend = Vector3(0.02, 0.0, 0.0)
	f.look = Basis(Vector3.RIGHT, 0.08)
	_hold(f, Vector3(-apart, -0.02, -0.34), Vector3(apart, 0.0, -0.34))


## A quick hop to the right, out of the way.
static func _dodge(f: Figure, t: float) -> void:
	var down := _during(t, 0.0, 0.25, 0.12) + _during(t, 0.55, 0.95, 0.15) * 0.8
	var up := _during(t, 0.18, 0.62, 0.18)
	var wide := _during(t, 0.10, 0.90, 0.2)
	f.hips.origin.y += -0.16 * down + 0.12 * up
	f.hips.basis = Basis(Vector3.BACK, -0.25 * up + 0.12 * down)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i].origin += Vector3(side * 0.13 * wide, up * (0.16 if i == 1 else 0.10), 0.0)
	f.bend = Vector3(0.25 * down, 0.0, 0.25 * up)
	_hold(
		f,
		Vector3(-0.25, -0.44, -0.10).lerp(Vector3(-0.50, 0.12, -0.12), wide),
		Vector3(0.25, -0.44, -0.10).lerp(Vector3(0.50, 0.25, -0.10), wide)
	)


## A beginner: skis like a slice of pizza, arms out stiffly, leaning onto one ski and the other.
static func _plough(f: Figure, a: float) -> void:
	var lies := -sin(a)
	f.skis = Figure.Skis.WORN
	f.has_poles = false
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i] = Transform3D(
			Basis(Vector3.UP, side * 0.36) * Basis(Vector3.BACK, side * 0.12),
			Vector3(side * 0.27, 0.0, 0.03)
		)
		f.knees[i] = Vector3(side * 0.05, 0.0, -1.0)
	f.hips = Transform3D(
		Basis(Vector3.BACK, lies * 0.10), Vector3(-lies * 0.10, 0.75 + 0.015 * cos(a * 6.0), 0.12)
	)
	f.bend = Vector3(0.30, lies * 0.10, -lies * 0.20)
	f.look = Basis(Vector3.UP, -lies * 0.2) * Basis(Vector3.RIGHT, -0.12)
	_hold(f, Vector3(-0.50, -0.14 + 0.08 * lies, -0.20), Vector3(0.50, -0.14 - 0.08 * lies, -0.20))


## First half: telling a story with both hands. Second half: listening, nodding and laughing.
static func _chat(f: Figure, t: float) -> void:
	var tells := _during(t, 0.0, 0.50, 0.06)
	var big := _during(t, 0.30, 0.46, 0.05)  # "it was THIS big"
	var points := _during(t, 0.10, 0.24, 0.05)
	var laughs := _during(t, 0.44, 0.64, 0.05)
	var nods := _during(t, 0.68, 0.84, 0.03) * sin(t * TAU * 12.0)
	var shake := laughs * sin(t * TAU * 24.0)
	_shift_weight(f, _key(t, [0.0, 0.03, 0.22, -0.035, 0.5, 0.0, 0.7, 0.04, 1.0, 0.03]))
	f.bend += Vector3(
		0.05 + 0.10 * tells * absf(sin(t * TAU * 3.0)) - 0.16 * laughs + 0.035 * shake,
		0.12 * tells * sin(t * TAU * 4.0),
		0.0
	)
	f.look = (
		Basis(Vector3.UP, -0.45 * points)
		* Basis(Vector3.RIGHT, 0.20 * laughs + 0.10 * nods + 0.05 * shake)
		* Basis(Vector3.BACK, 0.12 * _during(t, 0.66, 0.96, 0.08))
	)
	var beat := 0.05 * tells * sin(t * TAU * 8.0)
	var left := Vector3(-0.23, -0.44, -0.12).lerp(Vector3(-0.20, -0.26 + beat, -0.32), tells)
	var right := Vector3(0.23, -0.44, -0.12).lerp(Vector3(0.22, -0.20 - beat, -0.34), tells)
	right = right.lerp(Vector3(0.44, 0.10, -0.30), points)
	left = left.lerp(Vector3(-0.52, -0.02, -0.22), big)
	right = right.lerp(Vector3(0.52, -0.02, -0.22), big)
	# Listening with folded arms, then a hand on the belly from laughing.
	var folds := _during(t, 0.62, 0.98, 0.06)
	left = left.lerp(Vector3(0.08, -0.26, -0.24), folds)
	right = right.lerp(Vector3(-0.08, -0.21, -0.27), folds)
	_hold(f, left, right.lerp(Vector3(0.04, -0.36, -0.22), laughs))


## Taking a picture: closer together, please! A step aside, knees bent, click, thumbs up.
static func _shoot(f: Figure, t: float) -> void:
	var waves := _during(t, 0.04, 0.32, 0.06)
	var low := _during(t, 0.36, 0.74, 0.08)
	var well := _during(t, 0.76, 0.94, 0.05)
	f.hips.origin += Vector3(0.0, -0.20 * low, 0.05 * low)
	f.bend = Vector3(0.05 + 0.20 * low, 0.0, 0.10 * waves)
	f.look = Basis(Vector3.RIGHT, -0.10 * low)
	f.solve_trunk()
	var from := f.shoulders()
	# The camera stays in the right hand in front of the face, see Scenes.
	var eye := f.bones[Figure.HEAD] * Vector3(0.10, 0.02, -0.26)
	var left := Vector3(-0.24, -0.38, -0.14)
	left = left.lerp(Vector3(-0.40 + 0.14 * sin(t * TAU * 7.0), 0.16, -0.30), waves)
	left = left.lerp(Vector3(-0.34, 0.12, -0.34), well)
	f.hands = [(from * left).lerp(eye + Vector3(-0.18, 0.0, 0.0), low), eye]
	f.poles[1] = Vector3(0.0, -1.0, 0.2)
	f.solve_limbs()


## Being in the picture: a hand on the hip, then both arms up, then a bow.
static func _strike_poses(f: Figure, t: float) -> void:
	var proud := _during(t, 0.02, 0.36, 0.06)
	var hurray := _during(t, 0.38, 0.74, 0.06)
	var bow := _during(t, 0.78, 0.98, 0.07)
	_shift_weight(f, 0.05 * proud)
	f.hips.origin += Vector3(0.0, 0.0, 0.07 * bow)
	f.feet[0].origin.y += 0.20 * hurray
	f.feet[0].origin.z += 0.22 * hurray
	f.feet[0].basis *= Basis(Vector3.RIGHT, -0.7 * hurray)
	f.hips.origin.x += 0.07 * hurray
	f.bend += Vector3(0.02 - 0.12 * hurray + 0.75 * bow, 0.25 * proud, 0.10 * hurray)
	f.look = Basis(Vector3.UP, 0.25 * proud) * Basis(Vector3.RIGHT, 0.10 * hurray - 0.5 * bow)
	var left := Vector3(-0.25, -0.45, -0.10).lerp(Vector3(-0.44, 0.40, -0.05), hurray)
	var right := Vector3(0.25, -0.45, -0.10).lerp(Vector3(0.24, -0.34, 0.02), proud)
	right = right.lerp(Vector3(0.44, 0.44, -0.05), hurray)
	_hold(
		f,
		left.lerp(Vector3(-0.50, -0.10, 0.10), bow),
		right.lerp(Vector3(-0.05, -0.32, -0.26), bow)
	)


## Bending down for snow, patting it onto the snowman, stepping back to look at it.
static func _build(f: Figure, t: float) -> void:
	var scoops := _during(t, 0.02, 0.26, 0.09)
	var pats := _during(t, 0.28, 0.72, 0.06)
	var looks := _during(t, 0.76, 0.97, 0.06)
	f.hips.origin += Vector3(0.0, -0.36 * scoops - 0.06 * pats, 0.16 * scoops + 0.05 * looks)
	f.hips.basis = Basis(Vector3.RIGHT, -0.35 * scoops)
	f.feet[0].origin.z -= 0.12
	f.bend = Vector3(
		0.65 * scoops + 0.25 * pats - 0.06 * looks, 0.12 * pats * sin(t * TAU * 8.0), 0.0
	)
	f.look = (
		Basis(Vector3.BACK, 0.25 * looks * sin(t * TAU * 4.0))
		* Basis(Vector3.RIGHT, -0.5 * scoops - 0.15 * pats)
	)
	var clap := sin(t * TAU * 8.0)
	var left := Vector3(-0.24, -0.44, -0.12).lerp(Vector3(-0.12, -0.44, -0.30), scoops)
	var right := Vector3(0.24, -0.44, -0.12).lerp(Vector3(0.12, -0.44, -0.30), scoops)
	left = left.lerp(Vector3(-0.16, -0.12 + 0.07 * clap, -0.42 - 0.04 * clap), pats)
	right = right.lerp(Vector3(0.16, -0.12 - 0.07 * clap, -0.42 + 0.04 * clap), pats)
	# Hands on the hips: not bad!
	_hold(
		f,
		left.lerp(Vector3(-0.26, -0.33, 0.02), looks),
		right.lerp(Vector3(0.26, -0.33, 0.02), looks)
	)


## Picks up snow, presses it, winds up and throws at 0.25. Half a round later the answer comes.
static func _snowball(f: Figure, t: float) -> void:
	var scoop := maxf(_during(t, -0.05, 0.08, 0.05), smoothstep(0.93, 1.0, t))
	var press := _during(t, 0.07, 0.16, 0.03)
	var wind := _during(t, 0.15, 0.245, 0.05)
	var throws := _during(t, 0.225, 0.36, 0.03)
	var laughs := _during(t, 0.38, 0.60, 0.05)
	var ducks := _during(t, 0.76, 0.90, 0.035)
	var shake := laughs * sin(t * TAU * 20.0)
	f.feet[0].origin.z = -0.20 * (1.0 - ducks)
	f.feet[1].origin.z = 0.16 * (1.0 - ducks)
	f.hips.origin += Vector3(
		0.0,
		-0.38 * scoop - 0.30 * ducks - 0.05 * wind - 0.05,
		0.12 * scoop + 0.11 * wind - 0.13 * throws + 0.05 * ducks
	)
	f.hips.basis = Basis(Vector3.UP, -0.35 * wind + 0.25 * throws)
	f.bend = Vector3(
		0.75 * scoop - 0.18 * wind + 0.40 * throws + 0.55 * ducks - 0.15 * laughs + 0.04 * shake,
		-0.55 * wind + 0.50 * throws,
		-0.15 * wind
	)
	f.look = Basis(Vector3.RIGHT, -0.4 * scoop + 0.12 * laughs - 0.35 * ducks)
	var left := Vector3(-0.26, -0.40, -0.14).lerp(Vector3(-0.10, -0.42, -0.30), scoop)
	var right := Vector3(0.26, -0.40, -0.14).lerp(Vector3(0.12, -0.42, -0.30), scoop)
	left = left.lerp(Vector3(-0.05, -0.18, -0.30), press).lerp(Vector3(-0.30, 0.10, -0.42), wind)
	right = right.lerp(Vector3(0.05, -0.16, -0.30), press).lerp(Vector3(0.42, 0.22, 0.24), wind)
	left = left.lerp(Vector3(-0.24, -0.38, 0.12), throws)
	right = right.lerp(Vector3(0.02, 0.02, -0.52), throws)
	# Arms over the head.
	left = left.lerp(Vector3(-0.12, 0.26, -0.16), ducks)
	right = right.lerp(Vector3(0.12, 0.28, -0.14), ducks)
	_hold(f, left, right.lerp(Vector3(0.06, -0.34, -0.22), laughs))


## Where the two hands hold each other, seen from who sits in the snow.
static func _grip_at(t: float) -> Vector3:
	var up := smoothstep(0.32, 0.50, t)
	return Vector3(0.0, lerpf(0.72, 1.12, up), lerpf(-0.36, -0.68, up))


static func _help_holds(t: float) -> float:
	return _during(t, 0.20, LETS_GO + 0.05, 0.07)


## Sits in the snow, is pulled up, brushes off the snow, laughs, and slips again.
static func _helped(f: Figure, t: float) -> void:
	var up := smoothstep(0.32, 0.50, t) * (1.0 - smoothstep(0.90, 0.975, t))
	var slips := _during(t, 0.87, 0.99, 0.05)
	var brush := _during(t, 0.66, 0.82, 0.04)
	var beat := sin(t * TAU * 14.0)
	f.hips = Transform3D(
		Basis(Vector3.RIGHT, lerpf(0.35, -0.25 * sin(up * PI), up)),
		Vector3(0.0, lerpf(0.17, 0.90, up), lerpf(0.26, -0.24, up) - 0.10 * sin(up * PI))
	)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i].origin = Vector3(side * 0.13, 0.0, -0.26)
		f.knees[i] = Vector3(side * 0.12, 1.0, -0.6)
	f.bend = Vector3(
		lerpf(0.35, 0.05, up) + 0.45 * sin(up * PI) + 0.40 * brush, 0.15 * brush * beat, 0.0
	)
	var no := _during(t, 0.03, 0.18, 0.04) * sin(t * TAU * 11.0)
	f.look = Basis(Vector3.UP, 0.35 * no) * Basis(Vector3.RIGHT, 0.25 * (1.0 - up) - 0.4 * brush)
	f.solve_trunk()
	var from := f.shoulders()
	var props: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand := from * Vector3(side * 0.25, -0.44, -0.10)
		hand = hand.lerp(Vector3(side * 0.34, 0.08, 0.36), 1.0 - up)
		hand = hand.lerp(from * Vector3(side * 0.20, -0.52 + 0.06 * beat * side, -0.16), brush)
		props.append(hand.lerp(from * Vector3(side * 0.50, 0.22, -0.18), slips))
	props[1] = props[1].lerp(_grip_at(t), _help_holds(t))
	f.hands = props
	f.solve_limbs()


## Bends down, takes the hand and leans back with the whole weight.
static func _helper(f: Figure, t: float) -> void:
	var bows := _during(t, 0.10, 0.44, 0.10)
	var pulls := _during(t, 0.31, 0.56, 0.08)
	var laughs := maxf(_during(t, 0.68, 0.84, 0.05), _during(t, 0.93, 1.02, 0.04))
	f.feet[0].origin.z = -0.16
	f.feet[1].origin.z = 0.14
	f.hips.origin += Vector3(0.0, -0.18 * bows - 0.08 * pulls - 0.02, -0.02 * bows + 0.10 * pulls)
	f.hips.basis = Basis(Vector3.RIGHT, -0.40 * bows)
	f.bend = Vector3(0.75 * bows - 0.22 * pulls - 0.12 * laughs, 0.20 * bows, 0.0)
	f.bend.x += 0.035 * laughs * sin(t * TAU * 24.0)
	f.look = Basis(Vector3.RIGHT, -0.25 * (1.0 - smoothstep(0.32, 0.50, t)) + 0.10 * laughs)
	f.solve_trunk()
	var from := f.shoulders()
	var rest := from * Vector3(0.24, -0.42, -0.12).lerp(Vector3(0.05, -0.34, -0.22), laughs)
	var there := _grip_at(t)
	there = Vector3(-there.x, there.y, -there.z - PULLER)
	f.hands = [
		from * Vector3(-0.27, -0.40, 0.0).lerp(Vector3(-0.42, -0.15, 0.10), pulls),
		rest.lerp(there, _help_holds(t))
	]
	f.solve_limbs()
