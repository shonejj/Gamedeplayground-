class_name WayMarks
extends Node3D
## Shows where a run goes: poles in its colour along both edges, and a board with an arrow where it
## begins. Blue is for everybody, red is steeper, black is steep.

const COLOURS: Array[Color] = [Color("2f6fd6"), Color("d8402f"), Color("23272e")]
const GAP := 2  # a pole at every second point of a run, on both sides
const PIECE := 24  # so many poles belong together
const FAR := 420.0
const SIZE := 1.35  # bigger than real ones, to be seen from high above

var land: Land
var rider: Rider


func _ready() -> void:
	_add_signs()  # first, so that no pole stands in front of one
	for title: String in Land.places.runs:
		var look: Array = Land.places.looks[title]
		var colour := COLOURS[int(look[1])]
		var spots := _edges(Land.places.runs[title], look[0] + 1.6, title)
		for from in range(0, spots.size(), PIECE):
			var poles := Gates.new()
			poles.model = "piste_pole"
			poles.middle = 0.0
			poles.reach = 0.6
			poles.far = FAR
			poles.rider = rider
			poles.spots = spots.slice(from, from + PIECE)
			poles.colours = [colour]
			add_child(poles)


## Where poles stand: not in the middle of another run, on a cliff, or on a building site.
func _edges(run: Array, out: float, title: String) -> Array[Transform3D]:
	var spots: Array[Transform3D] = []
	for i in range(1, run.size() - 1, GAP):
		var at := Land.vec(run[i])
		var way := (Land.vec(run[i + 1]) - Land.vec(run[i - 1])) * Vector3(1, 0, 1)
		var aside := way.normalized().cross(Vector3.UP)
		for side: float in [-1.0, 1.0]:
			var p := at + aside * side * out
			p.y = land.height_at(p.x, p.z)
			if absf(p.y - at.y) < 6.0 and _is_free(p, title):
				var turn := Basis(Vector3.UP, atan2(way.x, way.z))
				spots.append(Transform3D(turn.scaled(Vector3.ONE * SIZE), p))
	return spots


func _is_free(at: Vector3, title: String) -> bool:
	if land.normal_at(at.x, at.z, 2.0).y < 0.72 or land.touching(at, 0.8) != Vector4.ZERO:
		return false
	for id: String in Land.places.pads:
		var pad: Array = Land.places.pads[id]
		if Vector2(at.x - pad[0], at.z - pad[2]).length() < minf(pad[3], 30.0) * 0.8:
			return false
	for other: String in Land.places.runs:
		if other == title:
			continue
		var room: float = Land.places.looks[other][0] + 1.0
		for p: Array in Land.places.runs[other]:
			if Vector2(at.x - p[0], at.z - p[2]).length_squared() < room * room:
				return false
	return true


func _add_signs() -> void:
	var spots: Array[Transform3D] = []
	var colours: Array[Color] = []
	for title: String in Land.places.runs:
		var run: Array = Land.places.runs[title]
		if run[0][1] - run[-1][1] < 40.0:
			continue
		var look: Array = Land.places.looks[title]
		# At the start, and again half way for those who come in from the side.
		for i: int in [4, run.size() / 2]:
			var at := Land.vec(run[i])
			var way := (Land.vec(run[i + 2]) - Land.vec(run[i - 2])) * Vector3(1, 0, 1)
			var aside := way.normalized().cross(Vector3.UP) * (float(look[0]) + 2.4)
			var p := at + (aside if _is_steep_beside(at, aside) else -aside)
			p.y = land.height_at(p.x, p.z)
			# Turned a little towards those who come down.
			spots.append(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z) + PI), p))
			colours.append(COLOURS[int(look[1])])
			land.add_solid(p, 1.0, p.y + 2.5)
	Kit.scatter(self, "run_sign", spots, FAR, colours)


## Is the ground more level on the other side? Used to put things on the better side of a run.
func _is_steep_beside(at: Vector3, aside: Vector3) -> bool:
	var here := absf(land.height_at(at.x + aside.x, at.z + aside.z) - at.y)
	return here < absf(land.height_at(at.x - aside.x, at.z - aside.z) - at.y)
