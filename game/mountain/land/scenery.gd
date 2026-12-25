class_name Scenery
extends Node3D
## Plants the forests and puts up everything that stands still.

const TILE := 256.0
## How far away cliffs are drawn in detail, and cliffs and loose rocks at all, from fast devices to
## slow ones. Beyond that only the painted ground shows the stone.
const CLIFF_NEAR: Array[float] = [290.0, 210.0, 0.0, 0.0]
const CLIFF_FAR: Array[float] = [1500.0, 900.0, 600.0, 400.0]
const ROCK_FAR: Array[float] = [700.0, 400.0, 260.0, 160.0]
const RED := Color("d9573f")
const BLUE := Color("3b6fd1")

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
		land.add_solid(at, 4.4 * size, at.y + 7.0 * size)
		i += 1
	for k in 3:
		Kit.many(self, "house_%d" % k, spots[k])


func _add_stations() -> void:
	for lift: Dictionary in Land.places.lifts:
		var first := Land.vec(lift.supports[0].p)
		var last := Land.vec(lift.supports[-1].p)
		var yaw := atan2(first.x - last.x, first.z - last.z)
		for stop: String in lift.stops:
			var pad: Array = Land.places.pads[stop]
			var node := Kit.put(
				self, "station_big" if stop in ["base", "highdeck"] else "station_small"
			)
			node.position = Vector3(pad[0], pad[1], pad[2])
			node.rotation.y = yaw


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
		arches.append(_spot(at, yaw))
		for side: float in [-6.0, 6.0]:
			var post := at + Vector3(side, 0.0, 0.0).rotated(Vector3.UP, yaw)
			land.add_solid(post, 0.5, at.y + 6.0)
	Kit.many(self, "arch", arches)


## Boards stand in the snow beside the ski racks, and a sledge waits: here you can change.
func _add_gear(racks: Array[Transform3D]) -> void:
	var boards: Array[Transform3D] = []
	var surfers: Array[Transform3D] = []
	var sledges: Array[Transform3D] = []
	for rack in racks:
		var stuck := Basis(Vector3.RIGHT, PI / 2.0 - 0.16)
		for list: Array in [boards, surfers, sledges]:
			var x := 1.75 if list == boards else (2.2 if list == surfers else -2.1)
			var at := rack * Vector3(x, 0.0, 0.1)
			var spot := _spot(_on_ground(at.x, at.z), rack.basis.get_euler().y)
			spot = spot.scaled_local(Vector3.ONE * People.SIZE)
			if list != sledges:
				spot = spot * Transform3D(stuck, Vector3(0.0, 0.56, 0.0))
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
				racks: [right + 3.0, 7.0], signs: [right + 7.0, -5.0], benches: [right + 4.0, -9.0]
			}
			for list: Array in spots:
				var p := (
					middle + Vector3(spots[list][0], 0.0, spots[list][1]).rotated(Vector3.UP, yaw)
				)
				list.append(_spot(_on_ground(p.x, p.z), yaw + 0.3))
			for side: float in [-4.6, 4.6]:
				var p := middle + Vector3(right + 5.6, 0.0, side).rotated(Vector3.UP, yaw)
				lamps.append(_spot(_on_ground(p.x, p.z)))
	var square: Array = Land.places.pads.village
	for i in 8:
		var a := i * TAU / 8.0
		lamps.append(_spot(_on_ground(square[0] + cos(a) * 21.0, square[2] + sin(a) * 15.0)))
	for p: Vector2 in [
		Vector2(-52, 806), Vector2(-440, 452), Vector2(-792, 118), Vector2(-96, 588)
	]:
		men.append(_spot(_on_ground(p.x, p.y), PI + p.x))
	for p: Vector2 in [
		Vector2(-66, 792), Vector2(-50, 795), Vector2(-436, 432), Vector2(-642, -432)
	]:
		benches.append(_spot(_on_ground(p.x, p.y), p.y))
	# Netting where a run passes a drop.
	for run: Array in Land.places.runs.values():
		for i in range(2, run.size() - 2):
			var at := Land.vec(run[i])
			var way := (Land.vec(run[i + 1]) - Land.vec(run[i - 1])) * Vector3(1, 0, 1)
			for side: float in [-1.0, 1.0]:
				var out := way.normalized().cross(Vector3.UP) * side
				var edge := at + out * 14.0
				var drop := (
					land.height_at(edge.x, edge.z)
					- land.height_at(edge.x + out.x * 9.0, edge.z + out.z * 9.0)
				)
				if drop > 7.0 and land.cover_at(edge.x, edge.z).r < 0.1:
					for k in 2:
						var p := edge + way.normalized() * 6.0 * k
						if land.cover_at(p.x, p.z).r > 0.1:
							continue
						nets.append(_spot(_on_ground(p.x, p.z), atan2(-way.z, way.x)))
	land.seats.append_array(benches)
	land.racks.append_array(racks)
	_add_gear(racks)
	Kit.scatter(self, "net", nets, 400.0)
	Kit.scatter(self, "lamp", lamps, 600.0)
	Kit.scatter(self, "bench", benches, 260.0)
	Kit.scatter(self, "ski_rack", racks, 320.0)
	Kit.scatter(self, "signpost", signs, 320.0)
	Kit.scatter(self, "snowman", men, 420.0)
