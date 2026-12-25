class_name MovesBoards
## How the crowd rides snowboards and sledges, see Moves. The board is the left ski made wide, the
## right one is gone. The sledge is a model of its own, drawn below them.

const STANCE := 0.26  # metres from the middle of the board to each foot
const AS_BOARD := Vector3(2.75, 1.0, 0.88)  # a ski of this size looks like a board
const SEAT := 0.385
const REST := Vector3(0.155, 0.17, -0.55)  # the right boot on a runner

static var _fall: Tumble
static var _floor: Moves.Flat
static var _fallen := 0.0
static var _lying: Array[Transform3D] = []


## Puts the figure into the movement at t, 0 to 1. Returns false for names it does not know.
static func pose(move: String, f: Figure, t: float) -> bool:
	var a := t * TAU
	match move:
		"board_carve":
			_ride(f, -sin(a) * 0.55, 0.0, 0.0)
		"board_wave":
			_ride(f, 0.0, 0.0, 0.0)
			var high := Vector3(-0.42 + 0.14 * sin(a * 2.0), 0.46, -0.10)
			_hold(f, f.shoulders() * high, f.hands[1])
			_show_board(f, Transform3D())
		"board_wobble":
			var much := smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.65, 1.0, t))
			_ride(f, sin(a * 1.5) * 0.4 * much, much, a * 2.0)
		"board_fall":
			_tumble(f, t)
		"board_rise":
			_rise(f, t)
		"board_sit":
			_sit(f, a)
		"sledge_ride":
			_sledge(f, -sin(a) * 0.5, 0.0, a)
		"sledge_cheer":
			_sledge(f, 0.0, 1.0, a * 2.0)
		"sledge_spin":
			var much := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.7, 1.0, t))
			_sledge(f, 0.35 * much, much, a * 3.0)
		_:
			return false
	return true


## Going along on the board, left foot in front. lies: leaning right is positive, on the toes.
## wild: how much the arms wheel round, at the angle whirl.
static func _ride(f: Figure, lies: float, wild: float, whirl: float) -> void:
	var toe := clampf(lies / 0.55, 0.0, 1.0)
	var heel := clampf(-lies / 0.55, 0.0, 1.0)
	var board := Transform3D(Basis(Vector3.BACK, -lies * 1.1), Vector3.ZERO)
	_strap_in(f, board)
	var height := 0.76 - 0.07 * toe - 0.14 * heel
	var hips := Vector3(sin(lies), cos(lies), 0.0) * height
	hips += board.basis.x * (0.08 * toe - 0.17 * heel) + Vector3(0.0, 0.0, 0.02)
	f.hips = Transform3D(
		(
			Basis(Vector3.BACK, -lies * 0.5)
			* Basis(Vector3.UP, 0.30 + 0.12 * heel - PI / 2.0)
			* Basis(Vector3.RIGHT, -0.22 + 0.20 * toe - 0.20 * heel)
		),
		hips
	)
	f.bend = Vector3(0.28 - 0.18 * toe + 0.12 * heel, 0.30 + 0.10 * heel, sin(whirl) * 0.35 * wild)
	f.look = Basis(Vector3.UP, -0.16 - lies * 0.3) * Basis(Vector3.RIGHT, -0.05)
	f.solve_trunk()
	var from := f.shoulders()
	var left := Vector3(-0.42, -0.26 + 0.12 * toe, -0.12)
	var right := Vector3(0.42, -0.22 - 0.20 * toe, -0.08 - 0.12 * heel)
	left = left.lerp(Vector3(-0.42, 0.25 * cos(whirl), 0.30 * sin(whirl)), wild)
	right = right.lerp(Vector3(0.42, -0.25 * cos(whirl), -0.30 * sin(whirl)), wild)
	_hold(f, from * left, from * right)
	_show_board(f, board)


## Both boots across the board, the front one turned out a little.
static func _strap_in(f: Figure, board: Transform3D) -> void:
	f.skis = Figure.Skis.WORN
	f.has_poles = false
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var turn := Basis(Vector3.UP, -PI / 2.0 - side * 0.18)
		f.feet[i] = board * Transform3D(turn, Vector3(0.0, 0.0, side * STANCE))


static func _hold(f: Figure, left: Vector3, right: Vector3) -> void:
	f.hands = [left, right]
	f.solve_limbs()


static func _show_board(f: Figure, board: Transform3D) -> void:
	var wide := Transform3D(board.basis * Basis.from_scale(AS_BOARD), board.origin)
	f.bones[Figure.LEFT + Figure.SKI] = wide
	f.bones[Figure.RIGHT + Figure.SKI] = Transform3D(Figure.NOWHERE, board.origin)


## A real fall like the skiers' own, but both feet stay on one board.
static func _tumble(f: Figure, t: float) -> void:
	var time: float = People.MOVES.board_fall[1]
	if t == 0.0:
		_ride(f, 0.3, 0.0, 0.0)
		_floor = Moves.Flat.new()
		_fall = Tumble.new()
		_fall.start(
			f,
			Transform3D.IDENTITY,
			Vector3(0.5, 2.2, -Moves.TUMBLE_SPEED),
			Vector3(-4.0, 1.0, -1.6)
		)
		_fallen = 0.0
	var count: int = People.MOVES.board_fall[0]
	var until := t * time * count / (count - 1.0)
	while _fallen < until:
		_fall.step(1.0 / Moves.STEPS, _floor, Rider.GRAVITY / People.SIZE, _slid(_fallen, time))
		_fallen += 1.0 / Moves.STEPS
	_fall.pose(f, Transform3D(Basis.IDENTITY, _slid(_fallen, time)))
	f.has_poles = false
	var middle := (f.feet[0].origin + f.feet[1].origin) * 0.5
	var along := (f.feet[1].origin - f.feet[0].origin).normalized()
	var up := f.feet[0].basis.y + f.feet[1].basis.y
	up = (up - along * up.dot(along)).normalized()
	var board := Transform3D(Basis(up.cross(along), up, along), middle)
	board.origin.y = maxf(middle.y, absf(along.y) * 0.7 + 0.02)
	_strap_in(f, board)
	f.solve()
	_show_board(f, board)
	if t * count > count - 1.5:
		_lying = f.bones.duplicate()
		_floor.free()


static func _slid(t: float, time: float) -> Vector3:
	return Vector3(0.0, 0.0, -Moves.TUMBLE_SPEED * (t - t * t / (2.0 * time)))


## Kneels up from the snow with both hands down, and stands.
static func _rise(f: Figure, t: float) -> void:
	var up := smoothstep(0.35, 0.95, t)
	_sit(f, 0.0)
	var sitting: Array[Transform3D] = f.bones.duplicate()
	_ride(f, -0.10 * sin(up * PI), 0.0, 0.0)
	f.blend(sitting, 1.0 - up)
	_show_board(f, Transform3D())
	if not _lying.is_empty():
		f.blend(_lying, 1.0 - smoothstep(0.0, 0.4, t))


## Resting in the snow behind the board, which stands on its heel edge.
static func _sit(f: Figure, a: float) -> void:
	var board := Transform3D(Basis(Vector3.BACK, 0.45), Vector3(0.40, 0.09, 0.0))
	_strap_in(f, board)
	f.hips = Transform3D(
		Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, 0.12), Vector3(-0.16, 0.15, 0.0)
	)
	f.knees = [Vector3(0.3, 1.0, 0.0), Vector3(0.3, 1.0, 0.0)]
	f.bend = Vector3(0.40 + 0.03 * sin(a), 0.12 * sin(a), 0.0)
	f.look = Basis(Vector3.UP, 0.5 * sin(a) - PI / 2.0)
	f.solve_trunk()
	var from := f.shoulders()
	_hold(f, from * Vector3(-0.18, -0.30, -0.36), from * Vector3(0.38, -0.50, 0.24))
	_show_board(f, board)


## Sitting on the sledge. steer: to the right, with that foot in the snow. up: arms in the air.
static func _sledge(f: Figure, steer: float, up: float, a: float) -> void:
	f.skis = Figure.Skis.HIDDEN
	f.has_poles = false
	f.hips = Transform3D(
		Basis(Vector3.BACK, -steer * 0.35) * Basis(Vector3.RIGHT, 0.16 + 0.14 * up),
		Vector3(steer * 0.10, SEAT, 0.13)
	)
	f.bend = Vector3(0.22 - 0.25 * up, -steer * 0.25, steer * 0.5 + 0.08 * sin(a) * up)
	f.look = Basis(Vector3.UP, -steer * 0.4) * Basis(Vector3.RIGHT, 0.12 * up)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var down := clampf(steer * side * 2.0, 0.0, 1.0)
		var foot := Vector3(REST.x * side, REST.y, REST.z)
		foot = foot.lerp(Vector3(side * 0.36, 0.04, -0.52), down)
		f.feet[i] = Transform3D(Basis(Vector3.RIGHT, lerpf(0.55, 0.30, down)), foot)
		f.knees[i] = Vector3(side * 0.25, 1.0, -0.1)
	f.solve_trunk()
	var from := f.shoulders()
	var hands: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var reins := Vector3(side * 0.15, -0.38, -0.36)
		var high := Vector3(side * (0.34 + 0.08 * sin(a + i)), 0.42 + 0.06 * cos(a + i), -0.10)
		hands.append(from * reins.lerp(high, up))
	f.hands = hands
	f.solve_limbs()
