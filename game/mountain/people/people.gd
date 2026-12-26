class_name People
## What everyone on the mountain shares: clothes, and the movements of the crowd.
##
## The crowd's movements (see Moves) are rows of a picture, so the graphics card can move hundreds
## of people by itself.

const WORLD := "res://mountain/world/"
const SIZE := 1.25
## Each movement: how many moments it is made of, and how many seconds it takes. Those that take
## none run at whatever speed people move.
const MOVES := {
	"carve": [36, 0.0],
	"stand": [40, 0.0],
	"talk": [48, 0.0],
	"ready": [36, 0.0],
	"walk": [24, 0.0],
	"skate": [32, 0.0],
	"sit": [24, 0.0],
	"hang": [24, 0.0],
	"tumble": [48, 1.5],
	"rise": [36, 1.4],
	"wobble": [32, 1.1],
	"wave": [24, 0.7],
	"cheer": [24, 0.6],
	"bench": [36, 0.0],
	"twirl": [16, 0.0],
	"slip": [48, 1.5],
	"get_up": [36, 1.4],
	"sway": [32, 1.1],
	"hail": [24, 0.7],
	"board_carve": [36, 0.0],
	"board_wave": [16, 0.7],
	"board_wobble": [20, 1.1],
	"board_fall": [32, 1.5],
	"board_rise": [24, 1.4],
	"board_sit": [14, 0.0],
	"sledge_ride": [20, 0.0],
	"sledge_cheer": [14, 0.7],
	"sledge_spin": [20, 1.1],
	"trip": [48, 1.5],
	"to_feet": [36, 1.4],
	"stagger": [32, 1.1],
	"hello": [24, 0.8],
	"applaud": [12, 0.4],
	"dodge": [20, 0.8],
	"plough": [36, 0.0],
	"chat": [72, 0.0],
	"shoot": [48, 0.0],
	"pose": [48, 0.0],
	"build": [48, 0.0],
	"snowball": [72, 0.0],
	"helped": [72, 0.0],
	"helper": [72, 0.0],
}
const PLAY := 8.0  # seconds that every small scene takes, see Scenes

## The time of the crowd in seconds. Everything it does by itself follows this clock.
static var clock := 0.0:
	set(now):
		clock = now
		material(true).set_shader_parameter("clock", now)

static var _live: ImageTexture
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
			made.set_shader_parameter("pose_tex", _read_moves())
			_live = ImageTexture.create_from_image(
				Image.create_empty(Figure.COUNT * 3, 1, false, Image.FORMAT_RGBAF)
			)
			made.set_shader_parameter("live_tex", _live)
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


## The first row of a movement in the picture.
static func first(move: String) -> int:
	if _first.is_empty():
		var rows := 0
		for id: String in MOVES:
			_first[id] = rows
			rows += MOVES[id][0]
	return _first[move]


## What the shader needs to know to show a movement at a moment, 0 to 1.
static func moment(move: String, t: float, style: int) -> Color:
	var from := first(move)
	var count: int = MOVES[move][0]
	var at := fposmod(t, 1.0) * count
	var i := int(at)
	return Color(from + i, from + (i + 1) % count, at - i, style)


## The same for something that happens once and then stays as it ended.
static func moment_once(move: String, t: float, style: int) -> Color:
	var from := first(move)
	var last: int = MOVES[move][0] - 1
	var at := clampf(t, 0.0, 1.0) * last
	var i := mini(int(at), last - 1)
	return Color(from + i, from + i + 1, at - i, style)


## Halfway from one moment to another.
static func between(a: Color, b: Color, much: float) -> Color:
	return Color(a.g if a.b > 0.5 else a.r, b.g if b.b > 0.5 else b.r, much, a.a)


## A movement that repeats by itself from now on, without any more work. phase: where it begins.
static func loop(move: String, phase: float, style: int) -> Color:
	return Color(first(move), MOVES[move][0], fposmod(phase, 1.0), -1.0 - style)


## The same for somebody's part in a small scene: all who play in it keep the same time.
static func play(move: String, phase: float, style: int) -> Color:
	return Color(first(move), MOVES[move][0], 2.0 + fposmod(phase, 1.0), -1.0 - style)


## Where such a movement is right now, 0 to 1. The shader counts in the same way.
static func loop_now(phase: float, style: int, is_play: bool) -> float:
	if is_play:
		return fposmod(phase + clock / PLAY, 1.0)
	return fposmod(phase + clock * (0.12 + 0.12 * fposmod(style * 0.618, 1.0)), 1.0)


## A pose that is worked out for this very moment. There is room for one, see HighFive.
static func live(style: int) -> Color:
	return Color(-1.0, -1.0, 0.0, style)


static func show_live(figure: Figure) -> void:
	var data := PackedFloat32Array()
	figure.write_row(data)
	material(true)
	_live.update(
		Image.create_from_data(Figure.COUNT * 3, 1, false, Image.FORMAT_RGBAF, data.to_byte_array())
	)


static func _read_moves() -> ImageTexture:
	var packed := FileAccess.get_file_as_bytes(WORLD + "moves.bin")
	var rows := 0
	for id: String in MOVES:
		rows += MOVES[id][0]
	var width := Figure.COUNT * 3
	var data := packed.decompress(width * rows * 8, FileAccess.COMPRESSION_GZIP)
	return ImageTexture.create_from_image(
		Image.create_from_data(width, rows, false, Image.FORMAT_RGBAH, data)
	)


## Axes for somebody who stands here: feet along the ground, the rest upright (see crowd.gdshader).
static func leaning(land: Land, turn: Basis, at: Vector3) -> Basis:
	if land.deck_at(at + Vector3.UP * 0.3):
		return turn
	var up := land.normal_at(at.x, at.z, 0.6)
	var x := turn.x
	var z := turn.z
	x.y = clampf(-(x.x * up.x + x.z * up.z) / up.y, -0.5, 0.5)
	z.y = clampf(-(z.x * up.x + z.z * up.z) / up.y, -0.5, 0.5)
	return Basis(x, turn.y, z)
