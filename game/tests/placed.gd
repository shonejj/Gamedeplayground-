class_name Placed
extends RefCounted
## Finds everything that stands inside something else. Looks at what the finished game really
## draws, so it does not matter who put a thing where. Used by overlap_test.gd and
## tools/world/check_world.py.
##
## All models are turned into small cubes. Two things in the same cube are inside each other.

const CELL := 0.3
const FEW := 4  # so many cubes in common are only a touch
const FOOT := 0.25  # what is lower than this in a model stands on the ground
const HANGS := 0.26  # metres of air under a foot that nobody sees
const TREE := Vector2(2.3, 8.6)  # reach of the branches and height of a tree of size 1
## Models that belong into each other.
const PAIRS := {
	"cafe": ["parasol"],
	"parasol": ["station_big", "station_small"],
	"light_string": ["light_string", "lamp", "station_big", "station_small", "tree_lights"],
	"station_big_glass": ["station_big"],
	"station_small_glass": ["station_small"],
	"drive": ["wheel", "station_big", "station_small"],
	"wheel": ["station_big", "station_small"],
	"bridge_post": ["plank"],
	"plank": ["plank"],
	"bank": ["bank", "lamp"],
	"goal": ["puck"],
	"flag_pole": ["flag_cloth"],
	"rock": ["rock"],
	"head": ["tower", "post"],
	"net": ["net"],
}
## These are not meant to stand on the ground.
const IN_THE_AIR: Array[String] = [
	"light_string",
	"tree_lights",
	"parasol",
	"wheel",
	"drive",
	"head",
	"flag_cloth",
	"plank",
	"station_big_glass",
	"station_small_glass",
	"bridge_post",
	"rock",
	"bank",
	"bell",
	"clapper",
	"bell_rope",
]
## These belong on a run, or give way when somebody skis into them.
const ON_RUNS: Array[String] = ["slalom", "piste_pole", "net", "rock"]
const LOOSE: Array[String] = ["wing", "wing_b", "wing_c", "skate_blade", "puck", "sled_away"]

var found: Array[String] = []

var _game: Mountain
var _land: Land
var _ids: Array[String] = []
var _places: Array[Transform3D] = []
var _cubes := {}  # Vector3i: which thing is there
var _models := {}  # id: its points


func _init(game: Mountain) -> void:
	_game = game
	_land = game.land


## All checks. Returns a line for each thing that is wrong.
func look() -> Array[String]:
	_collect()
	_fill()
	_check_ground()
	_check_runs()
	_check_trees()
	_check_open_ways()
	_check_cars()
	_check_people()
	return found


func count() -> int:
	return _ids.size()


func _collect() -> void:
	var names := {}
	Kit.mesh("cabin")
	for id: String in Kit._meshes:
		names[Kit._meshes[id]] = id
	for node: GeometryInstance3D in _game.find_children("*", "GeometryInstance3D", true, false):
		if _game.body.is_ancestor_of(node) or not node.is_visible_in_tree():
			continue
		if node is MeshInstance3D and (node as MeshInstance3D).mesh in names:
			_add(names[(node as MeshInstance3D).mesh], node.global_transform)
		elif node.has_meta(&"spots"):
			for spot: Transform3D in node.get_meta(&"spots"):
				_add(
					names[(node as MultiMeshInstance3D).multimesh.mesh],
					node.global_transform * spot
				)


func _add(id: String, place: Transform3D) -> void:
	# Tiny ones are samples that core/warm_up.gd shows the graphics card once.
	if id in LOOSE or id.begins_with("cliff") or place.basis.get_scale().y < 0.2:
		return
	# Not put anywhere yet: the sledges of the crowd.
	if place == Transform3D.IDENTITY:
		return
	_ids.append(id)
	_places.append(place)


## The kind of a thing: "house_2" and "house_0" are both a "house".
static func kind(id: String) -> String:
	var parts := id.rsplit("_", true, 1)
	return parts[0] if parts.size() == 2 and (parts[1].is_valid_int() or id == "head_chair") else id


## Points all over the surface of a model, close enough to fill every cube it goes through.
func _points(id: String, size: float) -> PackedVector3Array:
	var key := "%s %.1f" % [id, size]
	if key in _models:
		return _models[key]
	var faces := Kit.mesh(id).get_faces()
	var seen := {}
	var gap := CELL * 0.8 / size
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var u := faces[i + 1] - a
		var v := faces[i + 2] - a
		var n := maxi(1, ceili(u.length() / gap))
		var m := maxi(1, ceili(v.length() / gap))
		for k in n + 1:
			for l in m + 1:
				var s := float(k) / n
				var t := float(l) / m
				if s + t <= 1.0001:
					var p := a + u * s + v * t
					seen[Vector3i((p / gap).round())] = p
	var out := PackedVector3Array(seen.values())
	_models[key] = out
	return out


func _points_of(i: int) -> PackedVector3Array:
	return _points(_ids[i], snappedf(_places[i].basis.get_scale().y, 0.1))


static func _cube(at: Vector3) -> Vector3i:
	return Vector3i((at / CELL).floor())


func _say(what: String, a: String, at: Vector3, more := "") -> void:
	found.append("%-9s %-34s at (%.0f, %.0f, %.0f)  %s" % [what, a, at.x, at.y, at.z, more])


func _fill() -> void:
	var clashes := {}
	for i in _ids.size():
		var place := _places[i]
		var mine := {}
		for p in _points_of(i):
			mine[_cube(place * p)] = true
		for cube: Vector3i in mine:
			var other: int = _cubes.get(cube, -1)
			if other < 0:
				_cubes[cube] = i
			elif not _belong(_ids[i], _ids[other]):
				var pair := Vector2i(other, i)
				if pair not in clashes:
					clashes[pair] = [0, AABB(Vector3(cube), Vector3.ONE)]
				clashes[pair][0] += 1
				clashes[pair][1] = (clashes[pair][1] as AABB).merge(
					AABB(Vector3(cube), Vector3.ONE)
				)
	for pair: Vector2i in clashes:
		if clashes[pair][0] >= FEW:
			var box: AABB = clashes[pair][1]
			var deep := minf(box.size.x, box.size.z) * CELL
			_say(
				"OVERLAP",
				"%s in %s" % [_ids[pair.y], _ids[pair.x]],
				box.get_center() * CELL,
				"%.1f m deep, %d cubes" % [deep, clashes[pair][0]]
			)


static func _belong(a: String, b: String) -> bool:
	return kind(b) in PAIRS.get(kind(a), []) or kind(a) in PAIRS.get(kind(b), [])


## Under every foot there has to be ground, and nothing may have sunk into it.
func _check_ground() -> void:
	for i in _ids.size():
		if kind(_ids[i]) in IN_THE_AIR:
			continue
		var place := _places[i]
		var feet := {}
		var above := 0
		var under := 0
		var spot := Vector3.ZERO
		for p in _points_of(i):
			var at := place * p
			if p.y < FOOT:
				var foot := Vector2i(roundi(p.x * 1.5), roundi(p.z * 1.5))
				if foot not in feet or at.y < (feet[foot] as Vector3).y:
					feet[foot] = at
			elif p.y > FOOT + 0.2:
				above += 1
				under += int(at.y < _land.height_at(at.x, at.z) - 0.15)
		var gaps := {}
		for foot: Vector2i in feet:
			var at: Vector3 = feet[foot]
			gaps[foot] = at.y - _land.floor_at(at + Vector3.UP * 0.8)
		var air := 0.0
		for foot: Vector2i in feet:
			# The rim of a heap of snow may hang a little beside a leg that stands well.
			var gap: float = gaps[foot]
			for dx: int in [-1, 0, 1]:
				for dz: int in [-1, 0, 1]:
					gap = minf(gap, gaps.get(foot + Vector2i(dx, dz), INF))
			if gap > air:
				air = gap
				spot = feet[foot]
		if air > HANGS:
			_say("HANGS", _ids[i], spot, "%.1f m above the ground, from %s" % [air, place])
		# The ring of rock grows out of its ridge.
		if above > 0 and under > above * 0.12 and _ids[i] != "sun_gate":
			_say("BURIED", _ids[i], place.origin, "%d %% of it" % (100 * under / above))


func _check_runs() -> void:
	for i in _ids.size():
		if kind(_ids[i]) in ON_RUNS or kind(_ids[i]) in IN_THE_AIR:
			continue
		var worst := 0.0
		var where := Vector3.ZERO
		for p in _points_of(i):
			if p.y > 2.5:
				continue
			var at := _places[i] * p
			var deep := on_run(at)
			if deep > worst and at.y < _land.height_at(at.x, at.z) + 3.0:
				worst = deep
				where = at
		if worst > 0.6:
			_say("ON A RUN", _ids[i], where, "%.1f m from its edge" % worst)


## How far inside the edge of a run a place is.
func on_run(at: Vector3) -> float:
	var deep := 0.0
	if _land.cover_at(at.x, at.z).r < 0.5:
		return deep  # a road that ends in a village
	var here := Vector2(at.x, at.z)
	for title: String in Land.places.runs:
		var half: float = Land.places.looks[title][0]
		var line: Array = Land.places.runs[title]
		for k in line.size() - 1:
			var a := Vector2(line[k][0], line[k][2])
			if absf(a.x - here.x) + absf(a.y - here.y) > half + 30.0:
				continue
			var b := Vector2(line[k + 1][0], line[k + 1][2])
			var near := Geometry2D.get_closest_point_to_segment(here, a, b)
			deep = maxf(deep, half - near.distance_to(here))
	return deep


func _check_trees() -> void:
	for i in _ids.size():
		if kind(_ids[i]) in ["rock", "tree_lights", "light_string"]:
			continue
		var coarse := {}
		for p in _points_of(i):
			var at := _places[i] * p
			coarse[Vector3i(at.round())] = at
		var hits := {}
		var where := Vector3.ZERO
		for at: Vector3 in coarse.values():
			var tree := tree_at(at)
			if tree >= 0:
				hits[tree] = hits.get(tree, 0) + 1
				where = at
		for tree: int in hits:
			if hits[tree] > 1 or coarse.size() < 8:
				_say("IN A TREE", _ids[i], where, "%d places" % hits[tree])


## Whose branches are here, or -1.
func tree_at(at: Vector3, less := 0.45) -> int:
	for corner: Vector2 in [Vector2(-3, -3), Vector2(3, -3), Vector2(-3, 3), Vector2(3, 3)]:
		var square := Land.tree_square(at.x + corner.x, at.z + corner.y)
		if square < 0:
			continue
		var from := _land.tree_table[square] * Land.TREE
		var to := _land.tree_table[square + 3] * Land.TREE
		for i in range(from, to, Land.TREE):
			var size := _land.trees[i + 5]
			var high := (at.y - _land.trees[i + 7]) / (TREE.y * size)
			if high < 0.08 or high > 1.0:
				continue
			var away := Vector2(at.x - _land.trees[i + 3], at.z - _land.trees[i + 11]).length()
			if away < TREE.x * size * (1.0 - high) - less:
				return i
	return -1


## What is in a box of cubes, except some things. place, from, to: a box as in Solids.
func _in_box(place: Transform3D, from: Vector3, to: Vector3, but: Array[int]) -> Dictionary:
	var hits := {}
	var steps := ((to - from) / (CELL * 0.9)).ceil()
	for x in int(steps.x) + 1:
		for y in int(steps.y) + 1:
			for z in int(steps.z) + 1:
				var at := place * from.lerp(to, 0.0) + place.basis * (Vector3(x, y, z) * CELL * 0.9)
				var other: int = _cubes.get(_cube(at), -1)
				if other >= 0 and other not in but:
					hits[other] = hits.get(other, 0) + 1
	return hits


## Stairs, the way from there to the cars, and the front doors of houses.
func _check_open_ways() -> void:
	for lift in _game.lifts:
		for k in lift.stations.size():
			var station := lift.stations[k]
			var own: Array[int] = []
			for i in _ids.size():
				if _places[i].origin.distance_to(station.place.origin) < 0.5:
					own.append(i)
			var called: String = "%s, stop %d" % [lift.plan.name, k]
			var parts := {
				"on the stairs":
				[Vector3(station.right, 2.9, -3.0), Vector3(station.right + 2.4, 4.4, 3.0)],
				"before the stairs":
				[Vector3(station.right + 2.6, 1.9, -3.0), Vector3(station.right + 9.0, 3.4, 3.0)],
				"on the way to the cars":
				[Vector3(5.6, 2.6, -1.1), Vector3(station.right, 4.4, 1.1)],
			}
			for part: String in parts:
				var hits := _in_box(station.place, parts[part][0], parts[part][1], own)
				for i: int in hits:
					if kind(_ids[i]) != "light_string" or hits[i] > 3:
						_say("BLOCKED", _ids[i], _places[i].origin, "%s of %s" % [part, called])
	var i := 0
	for house: Dictionary in Land.places.houses:
		var turn := Basis(Vector3.UP, deg_to_rad(house.turn)).scaled(
			Vector3.ONE * float(house.size)
		)
		var place := Transform3D(turn, Land.vec(house.p))
		var door: Vector2 = [Vector2(-1.87, 3.3), Vector2(-2.06, 5.2), Vector2(-1.63, 3.4)][i % 3]
		var own: Array[int] = []
		for k in _ids.size():
			if _places[k].origin.distance_to(place.origin) < 0.1:
				own.append(k)
		var from := Vector3(door.x - 0.5, 0.9, door.y)
		var hits := _in_box(place, from, from + Vector3(1.0, 1.0, 2.2), own)
		for k: int in hits:
			_say("BLOCKED", _ids[k], _places[k].origin, "the door of house %d" % i)
		i += 1


## The room a car needs on its way, swinging to both sides.
func _check_cars() -> void:
	for lift in _game.lifts:
		var wide := 1.85 if lift.plan.kind == "chair" else 1.3
		var hits := {}
		var spots := {}
		var trees := {}
		var when := 0.0
		while when < lift.track.lap:
			var free := lift.track.free_at(when)
			var turn := Basis(Vector3.UP, lift.track.turn_at(when))
			var lean_most := 0.04 if _is_at_tower(lift.track, when) else 0.12
			for lean: float in [-lean_most, 0.0, lean_most] if free > 0.0 else [0.0]:
				var hangs := Transform3D(
					turn * Basis(Vector3.BACK, lean * free), lift.track.at(when)
				)
				for y: float in [-0.1, -1.0, -1.9, -2.9, -3.8, -4.7, -5.3]:
					# The arm first, then the car.
					for x: float in (
						[0.5] if y > -2.8 else [-wide, -wide / 2.0, 0.0, wide / 2.0, wide]
					):
						var at := hangs * Vector3(x, y, 0.0)
						var other: int = _cubes.get(_cube(at), -1)
						if other >= 0:
							hits[other] = hits.get(other, 0) + 1
							var from := _places[other].affine_inverse() * at
							spots[other] = (
								(spots.get(other, AABB(from, Vector3.ZERO)) as AABB).expand(from)
							)
						if y < -2.0 and tree_at(at) >= 0:
							trees[tree_at(at)] = at
			when += CELL * 0.8 / lift.track.pace_at(when)
		for i: int in hits:
			var text := "%d times by a car of %s, %s" % [hits[i], lift.plan.name, spots[i]]
			_say("HIT", _ids[i], _places[i].origin, text)
		for at: Vector3 in trees.values():
			_say("HIT", "tree", at, "by a car of %s" % lift.plan.name)


func _is_at_tower(track: Track, when: float) -> bool:
	for tower in track.towers:
		if absf(tower - when) * track.pace_at(when) < 5.0:
			return true
	return false


func _check_people() -> void:
	var crowd: Crowd = _game.get_node("Crowd")
	for person in crowd._idlers.people:
		var at := person.place.origin
		_check_person("somebody (%s)" % person.move, at, person.move == "bench")
		var gap := at.y - _land.floor_at(at + Vector3.UP * 0.5)
		if absf(gap) > 0.25 and person.move != "bench":
			_say("HANGS", "somebody (%s)" % person.move, at, "%.1f m" % gap)
	for line in _ski_lines(crowd):
		var said := {}
		for swing: float in [0.0, 1.6, 3.1, 4.7]:
			var along := 8.0
			while along < line.length - 12.0:
				var at := line.at(along, 8.0, along * Skier.WIGGLE + swing, Skier.WIGGLE)[0]
				at.y = _land.height_at(at.x, at.z)
				var thing := _thing_at(at)
				if thing >= 0 and thing not in said and kind(_ids[thing]) not in ON_RUNS:
					said[thing] = true
					_say(
						"SKI INTO",
						_ids[thing],
						at,
						"people on a run, %s of it" % _seen_from(thing, at)
					)
				along += 0.5
	for strollers in _game.find_children("*", "Strollers", true, false):
		for one: Strollers.Stroller in (strollers as Strollers)._people:
			var a := 0.0
			var said := {}
			while a < one.length:
				var at: Vector3 = (strollers as Strollers)._spot(one, a)
				var thing := _thing_at(at)
				if thing >= 0 and thing not in said:
					said[thing] = true
					_say(
						"WALK INTO", _ids[thing], at, "strollers, %s of it" % _seen_from(thing, at)
					)
				if tree_at(at + Vector3.UP * 1.2, 0.8) >= 0 and -1 not in said:
					said[-1] = true
					_say("WALK INTO", "tree", at, "strollers")
				a += 0.4


func _seen_from(thing: int, at: Vector3) -> String:
	return "%.1v" % (_places[thing].affine_inverse() * at)


func _ski_lines(crowd: Crowd) -> Array[SkiLine]:
	var lines: Array[SkiLine] = []
	for skier in crowd._skiers:
		if skier.line and skier.line not in lines:
			lines.append(skier.line)
	return lines


func _check_person(who: String, at: Vector3, sits: bool) -> void:
	var thing := _thing_at(at, 0.12 if sits else 0.22, sits)
	if thing >= 0 and not (sits and kind(_ids[thing]) in ["bench", "cafe"]):
		_say("INSIDE", "%s in %s" % [who, _ids[thing]], at)
	elif tree_at(at + Vector3.UP * 1.3, 0.7) >= 0:
		_say("INSIDE", "%s in a tree" % who, at)


## The thing around the body of somebody who stands here, or -1.
func _thing_at(at: Vector3, wide := 0.2, sits := false) -> int:
	var heights: Array[float] = [0.8, 1.2, 1.7]
	if sits:
		heights = [1.1, 1.5]
	for y in heights:
		for out: Vector2 in [
			Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)
		]:
			var other: int = _cubes.get(_cube(at + Vector3(out.x * wide, y, out.y * wide)), -1)
			if other >= 0:
				return other
	return -1
