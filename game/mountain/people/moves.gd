class_name Moves
## How the crowd's movements look, moment by moment. They are worked out once with the same Figure
## as the player's body and kept in world/moves.bin, so the game only has to read them:
##   godot --headless --path game res://tests/bake_moves.tscn

const TUMBLE_SPEED := 5.0  # metres per second the body starts with, for the figure's own size
const STEPS := 120.0
## The same movements on skates.
const ON_ICE := {"slip": "tumble", "get_up": "rise", "sway": "wobble", "hail": "wave"}

static var _is_skating := false
static var _lying: Array[Transform3D] = []  # how the body came to rest after the fall


## A flat floor to fall on.
class Flat:
	extends Land

	func floor_at(_at: Vector3) -> float:
		return 0.0


## All rows of the picture, for every movement in People.MOVES.
static func all_rows() -> PackedFloat32Array:
	var figure := Figure.new()
	var data := PackedFloat32Array()
	for move: String in People.MOVES:
		var count: int = People.MOVES[move][0]
		_is_skating = move in ON_ICE or move in ["skate", "twirl"]
		move = ON_ICE.get(move, move)
		if move == "tumble":
			_tumble(figure, count, data)
			continue
		for i in count:
			_neutral(figure)
			_do(move, figure, float(i) / count)
			figure.write_row(data)
	return data


## Knocked off the skis: a real fall, watched from a point that slides along and comes to rest.
static func _tumble(f: Figure, count: int, data: PackedFloat32Array) -> void:
	_neutral(f)
	_do("carve", f, 0.0)
	var ground := Flat.new()
	var fall := Tumble.new()
	var time: float = People.MOVES.tumble[1]
	var shoes := Figure.Skis.BLADES if _is_skating else Figure.Skis.WORN
	fall.start(f, Transform3D.IDENTITY, Vector3(0.6, 2.6, -TUMBLE_SPEED), Vector3(-4.6, 1.4, 0.9))
	var steps := int(time * STEPS)
	var row := 0
	for i in steps + 1:
		var t := minf(i / STEPS, time)
		var root := Vector3(0.0, 0.0, -TUMBLE_SPEED * (t - t * t / (2.0 * time)))
		while row < count and row * steps <= i * (count - 1):
			fall.pose(f, Transform3D(Basis.IDENTITY, root))
			f.skis = shoes
			f.has_poles = not _is_skating
			f.solve()
			f.write_row(data)
			row += 1
		fall.step(1.0 / STEPS, ground, Rider.GRAVITY / People.SIZE, root)
	_lying = f.bones.duplicate()
	ground.free()


static func _neutral(f: Figure) -> void:
	f.hips = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.915, 0.0))
	f.bend = Vector3.ZERO
	f.look = Basis.IDENTITY
	f.knees = [Vector3.ZERO, Vector3.ZERO]
	f.elbows = [Vector3.ZERO, Vector3.ZERO]
	f.skis = Figure.Skis.HIDDEN
	f.has_poles = false
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i] = Transform3D(Basis(Vector3.UP, -side * 0.2), Vector3(side * 0.12, 0.0, 0.0))


static func _hands(f: Figure, left: Vector3, right: Vector3, poles := Vector3.DOWN) -> void:
	if _is_skating:
		f.skis = Figure.Skis.BLADES
		f.has_poles = false
		f.hips.origin.y += Figure.BLADE_HIGH
		for i in 2:
			f.feet[i].origin.y += Figure.BLADE_HIGH
	f.solve_trunk()
	var from := f.shoulders()
	f.hands = [from * left, from * right]
	f.poles = [from.basis * (poles * Vector3(-1, 1, 1)), from.basis * poles]
	f.solve_limbs()


static func _do(move: String, f: Figure, t: float) -> void:
	if MovesBoards.pose(move, f, t):
		return
	var a := t * TAU
	match move:
		"carve":
			_carve(f, a)
		"stand":
			var sway := sin(a) * 0.035
			f.hips.origin += Vector3(sway, -absf(sway) * 0.2, 0.0)
			f.hips.basis = Basis(Vector3.BACK, sway * 1.2)
			f.bend = Vector3(0.03 + sin(a * 2.0) * 0.012, sin(a) * 0.08, -sway * 1.5)
			f.look = Basis(Vector3.UP, sin(a) * 0.55) * Basis(Vector3.RIGHT, -0.05)
			_hands(f, Vector3(-0.25, -0.46, -0.10), Vector3(0.25, -0.46, -0.10 - sway))
		"talk":
			var wave := maxf(sin(a), 0.0)
			f.hips.origin.x += cos(a) * 0.02
			f.bend = Vector3(0.04 + 0.03 * sin(a * 2.0), 0.10 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.2 * sin(a)) * Basis(Vector3.RIGHT, 0.08 * sin(a * 3.0))
			_hands(
				f,
				Vector3(-0.24, -0.34, -0.22 - 0.05 * sin(a * 2.0)),
				Vector3(0.26 + 0.10 * wave, -0.40 + 0.42 * wave, -0.16 - 0.18 * wave)
			)
		"ready":
			f.skis = Figure.Skis.WORN
			f.has_poles = true
			f.feet = [
				Transform3D(Basis.IDENTITY, Vector3(-0.13, 0.0, 0.03 * sin(a))),
				Transform3D(Basis.IDENTITY, Vector3(0.13, 0.0, -0.03 * sin(a)))
			]
			f.hips.origin = Vector3(0.015 * sin(a), 0.85, 0.05)
			f.bend = Vector3(0.26, 0.12 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.45 * sin(a)) * Basis(Vector3.RIGHT, -0.05)
			_hands(
				f,
				Vector3(-0.38, -0.30, -0.30),
				Vector3(0.38, -0.30, -0.30),
				Vector3(0.10, -1.0, 0.12)
			)
		"walk":
			_walk(f, t)
		"skate":
			_skate(f, a)
		"twirl":
			f.feet[0].basis = Basis.IDENTITY
			f.feet[0].origin.x = 0.0
			f.feet[1] = Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0.10, 0.36, -0.10))
			f.knees[1] = Vector3(0.85, 0.0, -0.55)
			f.look = Basis(Vector3.RIGHT, 0.2)
			_hands(f, Vector3(-0.10, 0.56, -0.05), Vector3(0.10, 0.56, -0.05))
		"sit":
			f.hips.origin = Vector3(0.0, 0.56, 0.0)
			f.bend = Vector3(0.05, 0.10 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.4 * sin(a))
			f.skis = Figure.Skis.WORN
			_legs_ahead(f, 0.42, 0.40, 0.07 * sin(a), 0.12)
			_hands(f, Vector3(-0.18, -0.42, -0.26), Vector3(0.18, -0.42, -0.26))
		"rise":
			_rise(f, t)
		"wobble":
			_wobble(f, t)
		"wave":
			_wave(f, a)
		"cheer":
			_cheer(f, a)
		"bench":
			f.hips.origin = Vector3(0.0, 0.50, 0.10)
			f.bend = Vector3(0.16 + 0.03 * sin(a), 0.14 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.5 * sin(a)) * Basis(Vector3.RIGHT, -0.04)
			_legs_ahead(f, 0.42, 0.38, 0.02 * sin(a), 0.05)
			_hands(f, Vector3(-0.15, -0.40, -0.28), Vector3(0.15, -0.38 + 0.05 * sin(a), -0.30))
		"hang":
			f.hips.origin = Vector3(0.0, 0.90, 0.0)
			f.hips.basis = Basis(Vector3.RIGHT, 0.18)
			f.bend = Vector3(0.05, 0.05 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.35 * sin(a)) * Basis(Vector3.RIGHT, -0.2)
			f.skis = Figure.Skis.WORN
			_legs_ahead(f, 0.56, 0.44, 0.05 * sin(a), 0.5)
			_hands(
				f,
				Vector3(-0.28, 0.28 + 0.04 * sin(a), -0.08),
				Vector3(0.28, 0.28 - 0.04 * sin(a), -0.08)
			)


## Linked turns down the hill. a: where in the pair of turns, 0 and PI are where the edges change.
static func _carve(f: Figure, a: float) -> void:
	var lies := -sin(a) * 0.55  # towards the middle of the turn, right is positive
	var height := 0.70 + 0.09 * cos(a * 2.0)
	f.skis = Figure.Skis.WORN
	f.has_poles = true
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i] = Transform3D(
			Basis(Vector3.BACK, -lies * 0.95),
			Vector3(side * 0.16, 0.0, -side * signf(lies) * 0.05 * absf(lies))
		)
	f.hips = Transform3D(
		Basis(Vector3.BACK, -lies * 0.5) * Basis(Vector3.RIGHT, -0.2),
		Vector3(sin(lies) * height, cos(lies) * height, 0.09)
	)
	f.bend = Vector3(0.36, lies * 0.35, lies * 0.45)
	f.look = Basis(Vector3.UP, -lies * 0.5)
	# Plant the pole on the side of the turn to come.
	var plant := cos(a)
	_hands(
		f,
		Vector3(-0.40, -0.30 + 0.10 * lies, -0.34 - 0.14 * maxf(plant, 0.0)),
		Vector3(0.40, -0.30 - 0.10 * lies, -0.34 - 0.14 * maxf(-plant, 0.0)),
		Vector3(0.16, -0.60, 0.72)
	)


static func _walk(f: Figure, t: float) -> void:
	const STEP := 0.62
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var phase := fposmod(t + 0.5 * i, 1.0)
		var foot := Vector3(side * 0.09, 0.0, 0.0)
		var pitch := 0.0
		if phase < 0.6:
			foot.z = (phase / 0.6 - 0.5) * STEP * 1.2
			pitch = -smoothstep(0.35, 0.6, phase) * 0.5
		else:
			var k := (phase - 0.6) / 0.4
			foot.z = (0.5 - smoothstep(0.0, 1.0, k)) * STEP * 1.2
			foot.y = sin(k * PI) * 0.10
			pitch = lerpf(-0.6, 0.3, k)
		f.feet[i] = Transform3D(Basis(Vector3.RIGHT, pitch), foot)
	var beat := t * TAU
	f.hips.origin.y = 0.885 + cos(beat * 2.0) * 0.015
	f.hips.basis = Basis(Vector3.UP, sin(beat) * 0.08)
	f.bend = Vector3(0.07, -sin(beat) * 0.18, 0.0)
	var swing := cos(beat) * 0.22
	_hands(f, Vector3(-0.24, -0.45, -0.10 + swing), Vector3(0.24, -0.45, -0.10 - swing))


static func _skate(f: Figure, a: float) -> void:
	var push := sin(a)  # weight on the right leg when positive
	f.hips = Transform3D(
		Basis(Vector3.UP, push * 0.2) * Basis(Vector3.RIGHT, -0.35),
		Vector3(push * 0.14, 0.74 + 0.04 * absf(push), 0.08)
	)
	f.bend = Vector3(0.5, -push * 0.3, 0.0)
	f.look = Basis.IDENTITY
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var free := maxf(-push * side, 0.0)  # this leg has just pushed off
		f.feet[i] = Transform3D(
			Basis(Vector3.UP, -side * 0.35 * free) * Basis(Vector3.RIGHT, -free * 0.3),
			Vector3(push * 0.14 + side * (0.07 + 0.34 * free), 0.13 * free * free, 0.30 * free)
		)
	_hands(
		f,
		Vector3(-0.30 - 0.1 * push, -0.34, -0.05 + 0.32 * push),
		Vector3(0.30 - 0.1 * push, -0.34, -0.05 - 0.32 * push)
	)


static func _legs_ahead(f: Figure, down: float, ahead: float, kick: float, pitch: float) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		f.feet[i] = Transform3D(
			Basis(Vector3.RIGHT, pitch + kick * side),
			f.hips.origin + Vector3(side * 0.12, -down, -ahead + kick * side)
		)


## Up again: roll onto the knees, push off with the poles, shake off the snow. t runs once.
static func _rise(f: Figure, t: float) -> void:
	var up := smoothstep(0.25, 0.85, t)
	var shake := sin(t * TAU * 5.0) * smoothstep(0.7, 0.8, t) * (1.0 - smoothstep(0.9, 1.0, t))
	f.skis = Figure.Skis.WORN
	f.has_poles = true
	f.feet = [
		Transform3D(Basis.IDENTITY, Vector3(-0.16, 0.0, 0.04)),
		Transform3D(Basis.IDENTITY, Vector3(0.16, 0.0, -0.04))
	]
	f.hips = Transform3D(
		Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.UP, shake * 0.25),
		Vector3(0.0, lerpf(0.42, 0.72, up), lerpf(0.20, 0.09, up))
	)
	f.bend = Vector3(lerpf(0.95, 0.36, up), shake * 0.5, 0.0)
	f.look = Basis(Vector3.UP, shake * 0.4) * Basis(Vector3.RIGHT, lerpf(-0.5, 0.0, up))
	var push := sin(clampf(t / 0.8, 0.0, 1.0) * PI)
	_hands(
		f,
		Vector3(-0.40, -0.30 - push * 0.10, -0.34 - push * 0.08),
		Vector3(0.40, -0.30 - push * 0.10, -0.34 - push * 0.08),
		Vector3(0.16, -0.60 - push * 0.4, 0.72 - push * 0.6)
	)
	if not _lying.is_empty():
		f.blend(_lying, 1.0 - smoothstep(0.0, 0.5, t))


## Nearly over: the arms wheel round, one ski comes up, and then it is fine again. t runs once.
static func _wobble(f: Figure, t: float) -> void:
	var much := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.65, 1.0, t))
	var a := t * TAU * 2.0
	_carve(f, 0.0)
	f.hips.origin += Vector3(sin(a) * 0.12, 0.06, 0.0) * much
	f.hips.basis = Basis(Vector3.BACK, -sin(a) * 0.30 * much) * f.hips.basis
	f.bend += Vector3(-0.25, sin(a) * 0.3, sin(a) * 0.45) * much
	f.feet[1].origin += Vector3(0.10, 0.20 * maxf(sin(a), 0.0), 0.0) * much
	f.feet[0].origin += Vector3(-0.10, 0.20 * maxf(-sin(a), 0.0), 0.0) * much
	f.feet[1].basis = Basis(Vector3.BACK, 0.35 * maxf(sin(a), 0.0) * much)
	f.feet[0].basis = Basis(Vector3.BACK, -0.35 * maxf(-sin(a), 0.0) * much)
	var round_left := Vector3(-0.55, 0.05 + 0.32 * sin(a * 1.5), 0.10 + 0.30 * cos(a * 1.5))
	var round_right := Vector3(0.55, 0.05 - 0.32 * sin(a * 1.5), 0.10 - 0.30 * cos(a * 1.5))
	_hands(
		f,
		Vector3(-0.40, -0.30, -0.48).lerp(round_left, much),
		Vector3(0.40, -0.30, -0.34).lerp(round_right, much),
		Vector3(0.16, -0.60, 0.72)
	)


## Skis straight on, one arm high and swinging: hello!
static func _wave(f: Figure, a: float) -> void:
	_carve(f, 0.0)
	f.hips.origin.y += 0.10
	f.bend = Vector3(0.18, 0.12, 0.05 * sin(a))
	f.look = Basis(Vector3.UP, 0.25)
	_hands(
		f,
		Vector3(-0.38, -0.30, -0.34),
		Vector3(0.30 + 0.16 * sin(a), 0.46, -0.10),
		Vector3(0.20, -0.75, 0.45)
	)


## Both arms up, bouncing on the toes.
static func _cheer(f: Figure, a: float) -> void:
	var hop := maxf(sin(a), 0.0)
	f.hips.origin.y += -0.07 + hop * 0.17
	for i in 2:
		f.feet[i].origin.y = hop * 0.10
		f.feet[i].basis *= Basis(Vector3.RIGHT, -0.4 * hop)
	f.bend = Vector3(-0.06, 0.06 * cos(a), 0.0)
	f.look = Basis(Vector3.RIGHT, 0.12)
	_hands(
		f,
		Vector3(-0.32 - 0.05 * cos(a), 0.40 + 0.08 * hop, -0.08),
		Vector3(0.32 - 0.05 * cos(a), 0.40 + 0.08 * hop, -0.08)
	)
