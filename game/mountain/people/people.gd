class_name People
## What everyone on the mountain shares: clothes, and the movements of the crowd.
##
## The crowd's movements are worked out once, with the same Figure as the player's. They are kept as
## rows of a picture, so the graphics card can move hundreds of people by itself.

const WORLD := "res://mountain/world/"
const SIZE := 1.25
## How many moments each movement is made of. They all repeat.
const MOVES := {
	"carve": 36,
	"stand": 40,
	"talk": 48,
	"ready": 36,
	"walk": 24,
	"skate": 32,
	"sit": 24,
	"hang": 24
}

static var _materials: Array[ShaderMaterial] = [null, null]
static var _meshes: Array[Mesh] = []
static var _first := {}


static func material(is_crowd: bool) -> ShaderMaterial:
	var i := int(is_crowd)
	if _materials[i] == null:
		var made := ShaderMaterial.new()
		made.shader = load("res://mountain/people/%s.gdshader" % ("crowd" if is_crowd else "rider"))
		made.set_shader_parameter("color_tex", load(WORLD + "people.png"))
		made.set_shader_parameter("mask_tex", load(WORLD + "people_mask.png"))
		made.set_shader_parameter("fold_tex", load(WORLD + "people_n.png"))
		made.set_shader_parameter("surface_tex", load(WORLD + "surface.png"))
		if is_crowd:
			made.set_shader_parameter("pose_tex", _write_moves())
		else:
			made.set_shader_parameter("snow_tex", load(WORLD + "snow.png"))
		_materials[i] = made
	return _materials[i]


## 0: for people close by. 1: a handful of triangles for those further away.
static func mesh(level: int) -> Mesh:
	if _meshes.is_empty():
		var scene := (load(WORLD + "people.glb") as PackedScene).instantiate()
		for id: String in ["person_near", "person_far"]:
			_meshes.append((scene.find_child(id) as MeshInstance3D).mesh)
		scene.free()
	return _meshes[level]


## What the shader needs to know to show a movement at a moment, 0 to 1.
static func moment(move: String, t: float, style: int) -> Color:
	if _first.is_empty():
		material(true)
	var count: int = MOVES[move]
	var at := fposmod(t, 1.0) * count
	var i := int(at) % count
	var first: int = _first[move]
	return Color(first + i, first + (i + 1) % count, at - floorf(at), style)


static func _write_moves() -> ImageTexture:
	var figure := Figure.new()
	var data := PackedFloat32Array()
	var rows := 0
	for move: String in MOVES:
		_first[move] = rows
		for i in int(MOVES[move]):
			_neutral(figure)
			_do(move, figure, float(i) / MOVES[move])
			figure.write_row(data)
			rows += 1
	var picture := Image.create_from_data(
		Figure.COUNT * 3, rows, false, Image.FORMAT_RGBAF, data.to_byte_array()
	)
	return ImageTexture.create_from_image(picture)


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
	f.solve_trunk()
	var from := f.shoulders()
	f.hands = [from * left, from * right]
	f.poles = [from.basis * (poles * Vector3(-1, 1, 1)), from.basis * poles]
	f.solve_limbs()


static func _do(move: String, f: Figure, t: float) -> void:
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
		"sit":
			f.hips.origin = Vector3(0.0, 0.56, 0.0)
			f.bend = Vector3(0.05, 0.10 * sin(a), 0.0)
			f.look = Basis(Vector3.UP, 0.4 * sin(a))
			f.skis = Figure.Skis.WORN
			_legs_ahead(f, 0.42, 0.40, 0.07 * sin(a), 0.12)
			_hands(f, Vector3(-0.18, -0.42, -0.26), Vector3(0.18, -0.42, -0.26))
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
