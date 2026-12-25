class_name Scenery
extends Node3D
## Plants the forests and puts up everything that stands still.

const TILE := 256.0
## How far away cliffs are drawn in detail, and cliffs and loose rocks at all, from fast devices to
## slow ones. Beyond that only the painted ground shows the stone.
const CLIFF_NEAR: Array[float] = [290.0, 210.0, 0.0, 0.0]
const CLIFF_FAR: Array[float] = [2200.0, 1300.0, 800.0, 500.0]
const ROCK_FAR: Array[float] = [700.0, 400.0, 260.0, 160.0]
const RED := Color("d9573f")
const BLUE := Color("3b6fd1")
const NET := 6.0  # length of a piece of netting
## The three kinds of houses as tools/world/make_kit.py builds them: length, height and depth of
## their walls, how high these begin, and the slope of the roof.
const HOUSES: Array[Vector3] = [
	Vector3(7.8, 3.2, 6.2), Vector3(8.6, 2.8, 5.8), Vector3(6.8, 4.0, 6.4)
]
const HOUSE_ROOFS: Array[float] = [34.0, 30.0, 38.0]
## Next to which place, and how far from its middle.
const MEN: Array[Array] = [
	["village", 8, 6], ["lakeside", -10, 12], ["owl", 8, 8], ["base", 26, -22]
]
const BENCHES: Array[Array] = [
	["village", -6, -8], ["village", 10, -5], ["lakeside", -6, -8], ["raven", -2, 8]
]
const HOUSE_BASE := 0.7

@export var land: Land
@export var rider: Rider

var _rocks: Array[MultiMeshInstance3D] = []
var _near_cliffs: Array[MultiMeshInstance3D] = []
var _far_cliffs: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	_drop_rocks()
	_set_cliffs()
	_add_houses()
	_add_stations()
	_add_bridges()
	_add_runs()
	_add_details()
	var marks := WayMarks.new()
	marks.land = land
	marks.rider = rider
	add_child(marks)
	var homes := Cosy.new()
	homes.land = land
	add_child(homes)
	var ice := Rink.new()
	ice.land = land
	ice.rider = rider
	add_child(ice)
	var great := Landmarks.new()
	great.land = land
	add_child(great)
	set_level(0)


## Broken stone is the most work of all to draw. Slow devices get less of it.
func set_level(i: int) -> void:
	for rock in _rocks:
		rock.visibility_range_end = ROCK_FAR[i]
	for cliff in _near_cliffs:
		cliff.visible = CLIFF_NEAR[i] > 0.0
		cliff.visibility_range_end = CLIFF_NEAR[i]
	for cliff in _far_cliffs:
		cliff.visibility_range_begin = CLIFF_NEAR[i]
		cliff.visibility_range_end = CLIFF_FAR[i]


func _drop_rocks() -> void:
	var rows := Land.read_rows("rocks.bin")
	var tiles := {}
	for i in range(0, rows.size(), 6):
		var at := Vector3(rows[i], rows[i + 1], rows[i + 2])
		var size := rows[i + 3]
		var key := Vector3i(floori(at.x / TILE), floori(at.z / TILE), int(rows[i + 5]))
		if key not in tiles:
			tiles[key] = [] as Array[Transform3D]
		tiles[key].append(_spot(at, rows[i + 4], size))
		land.add_solid(at, 0.75 * size, at.y + 0.7 * size)
	for key: Vector3i in tiles:
		_rocks.append(Kit.many(self, "rock_%d" % key.z, tiles[key], "boulder"))


## Walls of broken stone on every slope too steep for snow.
func _set_cliffs() -> void:
	var rows := Land.read_rows("cliffs.bin")
	var tiles := {}
	Holds.clear()
	for i in range(0, rows.size(), 7):
		var at := Vector3(rows[i], rows[i + 1], rows[i + 2])
		var turn := Basis(Vector3.UP, rows[i + 4]) * Basis(Vector3.RIGHT, -rows[i + 5])
		var key := Vector3i(floori(at.x / TILE), floori(at.z / TILE), int(rows[i + 6]))
		if key not in tiles:
			tiles[key] = [] as Array[Transform3D]
		tiles[key].append(Transform3D(turn.scaled(Vector3.ONE * rows[i + 3]), at))
		Holds.add(key.z, tiles[key][-1])
	for key: Vector3i in tiles:
		_near_cliffs.append(Kit.many(self, "cliff_%d" % key.z, tiles[key], "boulder"))
		_far_cliffs.append(Kit.many(self, "cliff_far_%d" % key.z, tiles[key], "boulder"))


func _spot(at: Vector3, turn := 0.0, size := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)


func _on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, land.height_at(x, z), z)


func _add_houses() -> void:
	var spots: Array = [
		[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]
	]
	var i := 0
	for house: Dictionary in Land.places.houses:
		var at := Land.vec(house.p)
		var size: float = house.size
		spots[i % 3].append(_spot(at, deg_to_rad(house.turn), size))
		_wall_in(i % 3, spots[i % 3][-1])
		i += 1
	for k in 3:
		Kit.many(self, "house_%d" % k, spots[k])


## Nobody walks through a house, and who lands on its roof slides down.
func _wall_in(kind: int, place: Transform3D) -> void:
	var size := HOUSES[kind]
	var half := Vector2(size.x, size.z) / 2.0
	var eaves := HOUSE_BASE + size.y
	var walls := land.solids
	walls.add(place, Vector3(-half.x, -2.0, -half.y), Vector3(half.x, eaves, half.y), "house")
	var steep := tan(deg_to_rad(HOUSE_ROOFS[kind]))
	var edge := eaves - steep * 0.85
	var out := Vector2(half.x + 0.85, half.y + 0.85)
	var roof := walls.add(place, Vector3(-out.x, edge, -out.y), Vector3(out.x, edge, out.y), "roof")
	roof.roof = Solids.Roof.GABLE
	roof.rise = steep * out.y * place.basis.get_scale().y
	# What leans on a wall reaches into the house, so that the way out of it is never through there.
	walls.add(place, Vector3(-half.x - 1.3, -1.0, -2.05), Vector3(0.0, 2.0, 2.05), "firewood")
	var door := -0.24 * size.x
	var front := half.y + (2.2 if kind == 1 else 0.0)
	land.ways.add(place, Vector3(door - 0.9, 0.0, front), Vector3(door + 0.9, 3.0, front + 3.0))
	if kind == 1:
		var porch := Vector3(half.x, HOUSE_BASE + 1.0, half.y + 2.15)
		walls.add(place, Vector3(-half.x, -1.0, 0.0), porch, "porch")
	elif kind == 2:
		var from := Vector3(0.0, HOUSE_BASE + 2.6, -2.1)
		walls.add(place, from, Vector3(half.x + 1.2, HOUSE_BASE + 3.7, 2.1), "balcony")


## A box to bump into around each of these things.
func _make_solid(id: String, spots: Array[Transform3D]) -> void:
	var size := Kit.mesh(id).get_aabb()
	for spot in spots:
		land.solids.add(spot, size.position, size.end, id)


func _add_stations() -> void:
	for lift: Dictionary in Land.places.lifts:
		var first := Land.vec(lift.supports[0].p)
		var last := Land.vec(lift.supports[-1].p)
		var yaw := atan2(first.x - last.x, first.z - last.z)
		for stop: String in lift.stops:
			var pad: Array = Land.places.pads[stop]
			var id := "station_big" if stop in Station.HALLS else "station_small"
			for part: String in [id, id + "_glass"]:
				var node := Kit.put(self, part, "things" if part == id else "glass")
				node.position = Vector3(pad[0], pad[1], pad[2])
				node.rotation.y = yaw
			Station.new(stop, yaw).add_solids(land)


func _add_bridges() -> void:
	for deck in land.decks:
		if deck.is_bridge:
			var bridge := Bridge.new()
			bridge.deck = deck
			bridge.rider = rider
			add_child(bridge)


func _add_runs() -> void:
	var gates: Array[Transform3D] = []
	var colours: Array[Color] = []
	for flag: Array in Land.places.slalom:
		gates.append(_spot(Land.vec(flag), deg_to_rad(flag[3]), 1.15))
		colours.append(RED if flag[4] == 0 else BLUE)
	var slalom := Gates.new()
	slalom.rider = rider
	slalom.spots = gates
	slalom.colours = colours
	add_child(slalom)
	var arches: Array[Transform3D] = []
	for arch: Array in Land.places.arches:
		var at := Land.vec(arch)
		var yaw := deg_to_rad(arch[3])
		var size: float = arch[4]
		arches.append(_spot(at, yaw, size))
		for side: float in [-14.2, 14.2]:
			var post := at + Vector3(side * size, 0.0, 0.0).rotated(Vector3.UP, yaw)
			land.add_solid(post, 0.8 * size, at.y + 9.5 * size)
	Kit.many(self, "arch", arches)


## Boards stand in the snow beside the ski racks, and a sledge waits: here you can change.
func _add_gear(racks: Array[Transform3D]) -> void:
	var boards: Array[Transform3D] = []
	var surfers: Array[Transform3D] = []
	var sledges: Array[Transform3D] = []
	for rack in racks:
		var stuck := Basis(Vector3.RIGHT, PI / 2.0 - 0.16)
		for list: Array in [boards, surfers, sledges]:
			var x := 2.35 if list == boards else (3.1 if list == surfers else -3.0)
			var at := rack * Vector3(x, 0.0, 0.1)
			var spot := _spot(_on_ground(at.x, at.z), rack.basis.get_euler().y)
			spot = spot.scaled_local(Vector3.ONE * People.SIZE)
			land.add_solid(spot.origin, 0.5 if list == sledges else 0.3, spot.origin.y + 1.5)
			if list != sledges:
				spot = spot * Transform3D(stuck, Vector3(0.0, 0.44, 0.0))
			list.append(spot)
	Kit.scatter(self, "snowboard_b", boards, 160.0)
	Kit.scatter(self, "surfer_b", surfers, 160.0)
	Kit.scatter(self, "sledge", sledges, 160.0)


## Small things that make places feel lived in.
func _add_details() -> void:
	var nets: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var benches: Array[Transform3D] = []
	var racks: Array[Transform3D] = []
	var signs: Array[Transform3D] = []
	var men: Array[Transform3D] = []
	for lift: Dictionary in Land.places.lifts:
		var first := Land.vec(lift.supports[0].p)
		var last := Land.vec(lift.supports[-1].p)
		var yaw := atan2(first.x - last.x, first.z - last.z)
		for stop: String in lift.stops:
			var pad: Array = Land.places.pads[stop]
			var middle := Vector3(pad[0], 0.0, pad[2])
			var right := 18.0 if stop in ["base", "highdeck"] else 11.0
			var spots := {
				racks: [right + 3.0, 7.0, 2.2],
				signs: [right + 7.0, -5.0, 1.0],
				benches: [right + 4.0, -9.0, 1.4]
			}
			for list: Array in spots:
				var off := Vector3(spots[list][0], 0.0, spots[list][1])
				_place(list, middle + off.rotated(Vector3.UP, yaw), yaw + 0.3, spots[list][2])
			for side: float in [-4.6, 4.6]:
				var p := middle + Vector3(right + 5.6, 0.0, side).rotated(Vector3.UP, yaw)
				if land.cover_at(p.x, p.z).r < 0.05:
					lamps.append(_spot(_on_ground(p.x, p.z)))
	for post in Cosy.square_posts(land):
		lamps.append(_spot(post))
	for spot: Array in MEN:
		_place(men, _beside(spot), PI + float(spot[1]), 1.6)
	for spot: Array in BENCHES:
		_place(benches, _beside(spot), spot[2], 1.4)
	# Netting where a run passes a drop.
	for title: String in Land.places.runs:
		var run: Array = Land.places.runs[title]
		var wide: float = Land.places.looks[title][0]
		for i in range(2, run.size() - 2):
			var at := Land.vec(run[i])
			var way := (Land.vec(run[i + 1]) - Land.vec(run[i - 1])) * Vector3(1, 0, 1)
			for side: float in [-1.0, 1.0]:
				var out := way.normalized().cross(Vector3.UP) * side
				var edge := at + out * (wide + 1.0)
				var drop := (
					land.height_at(edge.x, edge.z)
					- land.height_at(edge.x + out.x * 9.0, edge.z + out.z * 9.0)
				)
				if drop > 7.0:
					for k in 2:
						_add_net(nets, edge + way.normalized() * 6.0 * k, way.normalized())
	land.seats.append_array(benches)
	land.racks.append_array(racks)
	_add_gear(racks)
	_make_solid("bench", benches)
	_make_solid("ski_rack", racks)
	for spot in lamps + signs:
		land.add_solid(spot.origin, 0.16, spot.origin.y + 3.6)
	for spot in men:
		land.add_solid(spot.origin, 0.8, spot.origin.y + 2.9)
	Kit.scatter(self, "net", nets, 400.0)
	Kit.scatter(self, "lamp", lamps, 600.0)
	Kit.scatter(self, "bench", benches, 260.0)
	Kit.scatter(self, "ski_rack", racks, 320.0)
	Kit.scatter(self, "signpost", signs, 320.0)
	Kit.scatter(self, "snowman", men, 420.0)


func _beside(spot: Array) -> Vector3:
	var pad: Array = Land.places.pads[spot[0]]
	return Vector3(pad[0] + spot[1], 0.0, pad[2] + spot[2])


## Puts something as close to a spot as it finds room for it on even ground, and off the runs.
func _place(list: Array[Transform3D], wanted: Vector3, turn: float, room: float) -> void:
	for i in 60:
		var out := Vector3(sqrt(i) * 1.6, 0.0, 0.0).rotated(Vector3.UP, i * 2.4)
		var at := _on_ground(wanted.x + out.x, wanted.z + out.z)
		if land.has_room(at, room):
			list.append(_spot(at, turn))
			land.ways.add(_spot(at), Vector3(-room, 0, -room), Vector3(room, 2, room), "kept")
			return


## Six metres of netting that follow the ground, if it is even enough and beside the runs.
func _add_net(nets: Array[Transform3D], at: Vector3, way: Vector3) -> void:
	var a := _on_ground(at.x, at.z)
	var b := _on_ground(at.x + way.x * NET, at.z + way.z * NET)
	if absf(b.y - a.y) > NET * 0.6:
		return
	for i in 7:
		var p := a.lerp(b, i / 6.0)
		if absf(_on_ground(p.x, p.z).y - p.y) > 0.3:
			return
		if land.cover_at(p.x, p.z).r > 0.05 or land.touching(p, 0.8) != Vector4.ZERO:
			return
	var x := (b - a) / NET
	nets.append(Transform3D(Basis(x, Vector3.UP, Vector3(-way.z, 0.0, way.x)), a))
	for i in 3:
		var part := Transform3D(
			Basis(way, Vector3.UP, Vector3(-way.z, 0.0, way.x)), a.lerp(b, i / 3.0)
		)
		land.solids.add(part, Vector3(0.0, -1.0, -0.06), Vector3(NET / 3.0, 1.6, 0.06), "net")
