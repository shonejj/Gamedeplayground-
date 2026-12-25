class_name Holds
## Where the rock really is. The cliffs you see are models that stick out of the height data, so
## hands and feet ask here before they reach out.

const SQUARE := 32.0

## Which way the last thing faced that meet() has found, and whether it was a cliff.
static var facing := Vector3.UP
static var is_cliff := false

static var _walls: Array[Wall] = []
static var _squares := {}  # which walls touch a square of the map
static var _shapes := {}  # by kind of cliff


class Wall:
	var shape: TriangleMesh
	var back: Transform3D
	var turn: Basis
	var box: AABB


static func clear() -> void:
	_walls.clear()
	_squares.clear()


## A piece of cliff stands here.
static func add(kind: int, place: Transform3D) -> void:
	var mesh := Kit.mesh("cliff_%d" % kind)
	if kind not in _shapes:
		_shapes[kind] = mesh.generate_triangle_mesh()
	var wall := Wall.new()
	wall.shape = _shapes[kind]
	wall.back = place.affine_inverse()
	wall.turn = place.basis.orthonormalized()
	wall.box = place * mesh.get_aabb()
	var from := _square(wall.box.position)
	var to := _square(wall.box.end)
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			var key := Vector2i(x, z)
			if key not in _squares:
				_squares[key] = PackedInt32Array()
			_squares[key].append(_walls.size())
	_walls.append(wall)


## Is there a cliff so close that the height data is not good enough?
static func is_near(at: Vector3) -> bool:
	for i: int in _squares.get(_square(at), PackedInt32Array()):
		if _walls[i].box.grow(3.0).has_point(at):
			return true
	return false


## Follows a straight line to the first thing it meets: how far that is, or INF.
static func meet(land: Land, from: Vector3, way: Vector3, far: float) -> float:
	is_cliff = false
	var best := _meet_ground(land, from, way, far)
	var to := from + way * far
	for i: int in _squares.get(_square((from + to) * 0.5), PackedInt32Array()):
		var wall := _walls[i]
		if not wall.box.intersects_segment(from, to):
			continue
		var a := wall.back * from
		var b := wall.back * to
		var hit := wall.shape.intersect_segment(a, b)
		if hit:
			# Lengths along the line are the same share of it in every space.
			var here := far * a.distance_to(hit.position) / a.distance_to(b)
			if here < best:
				best = here
				facing = wall.turn * (hit.normal as Vector3)
				is_cliff = true
	if best < INF and not is_cliff:
		facing = _slope_at(land, from + way * best)
	return best


## The snow or stone as it is drawn, without the cliffs that stand on it: the same triangles.
static func ground_at(land: Land, x: float, z: float) -> float:
	var u := clampf((x + Land.HALF) / Land.CELL, 0.0, Land.COUNT - 1.001)
	var v := clampf((z + Land.HALF) / Land.CELL, 0.0, Land.COUNT - 1.001)
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	var k := j * Land.COUNT + i
	var h00 := land._ground[k]
	var h10 := land._ground[k + 1]
	var h01 := land._ground[k + Land.COUNT]
	var h11 := land._ground[k + Land.COUNT + 1]
	if (i + j) % 2 == 0:
		if a > b:
			return h00 + (h10 - h00) * a + (h11 - h10) * b
		return h00 + (h01 - h00) * b + (h11 - h01) * a
	if a + b < 1.0:
		return h00 + (h10 - h00) * a + (h01 - h00) * b
	return h11 + (h01 - h11) * (1.0 - a) + (h10 - h11) * (1.0 - b)


static func _slope_at(land: Land, at: Vector3) -> Vector3:
	const REACH := 0.7
	var east := ground_at(land, at.x + REACH, at.z) - ground_at(land, at.x - REACH, at.z)
	var south := ground_at(land, at.x, at.z + REACH) - ground_at(land, at.x, at.z - REACH)
	return Vector3(-east, 2.0 * REACH, -south).normalized()


static func _meet_ground(land: Land, from: Vector3, way: Vector3, far: float) -> float:
	const STEP := 0.6
	var above := from.y - ground_at(land, from.x, from.z)
	if above <= 0.0:
		return 0.0
	if way == Vector3.DOWN:
		return above if above <= far else INF
	var before := 0.0
	var t := STEP
	while before < far:
		var at := from + way * t
		var now := at.y - ground_at(land, at.x, at.z)
		if now <= 0.0:
			# Between two points the ground is nearly straight.
			for again in 3:
				var middle := before + (t - before) * above / (above - now)
				at = from + way * middle
				var there := at.y - ground_at(land, at.x, at.z)
				if there > 0.0:
					before = middle
					above = there
				else:
					t = middle
					now = there
			return before
		before = t
		above = now
		t += STEP
	return INF


static func _square(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))
