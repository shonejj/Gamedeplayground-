class_name Strollers
extends Node3D
## People out for a walk around the village and the valley station. Some pull a sledge. They make
## room for the player.

const POINTS := 72  # that make up a loop
const WIDER: Array[float] = [1.0, 0.93, 1.07, 0.86, 1.14, 0.79, 1.21, 0.72, 1.28, 1.36]
const ASIDE := 1.1  # nobody walks exactly in the middle of the way
const PACE := 1.25  # metres a second that their walk is made for, see Stride
const SEEN := 380.0
const ROOM := 2.6  # nobody comes closer to the player than this
const ROPE := 2.4  # from the walker to the middle of the sledge
## Where they walk: middle (a place in places.json), size of the loop, how many people.
## They walk around houses that stand in their way.
const LOOPS: Array[Array] = [
	["village", Vector2(43.0, 31.0), 8],
	["village", Vector2(34.0, 25.0), 6],
	["base", Vector2(35.0, 33.0), 5],
]

var land: Land
var rider: Rider

var _people: Array[Stroller] = []
var _throng := Throng.new()


class Stroller:
	var path: PackedVector2Array  # closed: the last point is the first
	var length: float
	var at: float  # metres along the path
	var pace: float  # metres a second, negative the other way around
	var aside: float
	var sled: Node3D
	var before := Vector3.ZERO
	var walked := 0.0  # pairs of steps


func setup(random: RandomNumberGenerator) -> void:
	for loop: Array in LOOPS:
		var path := _find_way(loop[0], loop[1])
		var length := 0.0
		for k in POINTS:
			length += path[k].distance_to(path[k + 1])
		for i: int in loop[2]:
			var one := Stroller.new()
			one.path = path
			one.length = length
			one.at = (i + random.randf() * 0.6) * length / loop[2]
			one.pace = random.randf_range(1.0, 1.5) * (1.0 if random.randf() < 0.6 else -1.0)
			one.aside = random.randf_range(-ASIDE, ASIDE)
			if i % 3 == 0:
				one.sled = Kit.put(self, "sled")
			_people.append(one)
	add_child(_throng)
	_throng.setup(Crowd.tints(_people.size(), random), random)


func _process(delta: float) -> void:
	_throng.begin()
	for i in _people.size():
		var one := _people[i]
		var here := _spot(one, 0.0)
		var is_seen := _throng.is_near(here, SEEN)
		if one.sled:
			one.sled.visible = is_seen
		if is_seen:
			_walk(i, one, delta)
	_throng.finish()


func _walk(i: int, one: Stroller, delta: float) -> void:
	one.at = fposmod(one.at + one.pace * delta, one.length)
	var at := _spot(one, one.at)
	var ahead := _spot(one, one.at + signf(one.pace) * 0.7)
	var way := (ahead - at) * Vector3(1, 0, 1)
	var off := (at - rider.position) * Vector3(1, 0, 1)
	if off.length() < ROOM:
		at += off.normalized() * (ROOM - off.length())
		at.y = land.height_at(at.x, at.z)
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	# The steps follow the way really gone, so no foot slides.
	var gone := Vector2(at.x - one.before.x, at.z - one.before.z).length()
	one.before = at
	if gone < 1.0:
		one.walked += gone * Stride.rate(PACE) / PACE
	var place := Transform3D(People.leaning(land, turn, at), at)
	_throng.put(i, place, People.moment("walk", one.walked + i * 0.37, _throng.style(i)))
	if one.sled:
		var behind := _spot(one, one.at - signf(one.pace) * ROPE)
		one.sled.position = behind
		one.sled.look_at(at * Vector3(1, 0, 1) + Vector3.UP * at.y, Vector3.UP)


## A place so many metres along the way of somebody.
func _spot(one: Stroller, along: float) -> Vector3:
	var k := fposmod(along / one.length, 1.0) * POINTS
	var i := mini(int(k), POINTS - 1)
	var way := one.path[i + 1] - one.path[i]
	var at := one.path[i].lerp(one.path[i + 1], k - i) + way.orthogonal().normalized() * one.aside
	return Vector3(at.x, land.height_at(at.x, at.y), at.y)


## A ring around a place that keeps clear of everything. For each direction there are several
## distances to choose from; the best row of them bends as little as possible.
func _find_way(place: String, loop: Vector2) -> PackedVector2Array:
	var pad: Array = Land.places.pads[place]
	var middle := Vector2(pad[0], pad[2])
	var cost: Array[float] = []
	cost.resize(WIDER.size())
	cost.fill(INF)
	cost[0] = 0.0
	var from: Array[PackedInt32Array] = []
	# Begin where nothing is in the way, because the ring closes there.
	var first := 0
	while first < POINTS and not _is_open(middle + _ring(first, loop)):
		first += 1
	for i in range(1, POINTS + 1):
		var next: Array[float] = []
		var back := PackedInt32Array()
		for k in WIDER.size():
			var best := INF
			var came := 0
			for j in WIDER.size():
				var bend := (WIDER[k] - WIDER[j]) * 60.0
				if cost[j] + bend * bend < best:
					best = cost[j] + bend * bend
					came = j
			var p := middle + _ring(i + first, loop) * WIDER[k]
			var before := middle + _ring(i + first - 1, loop) * WIDER[k]
			var is_open := _is_open(p) and _is_open((p + before) / 2.0)
			next.append(best + absf(WIDER[k] - 1.0) * 8.0 + (0.0 if is_open else 500.0))
			back.append(came)
		cost = next
		from.append(back)
	var path := PackedVector2Array()
	path.resize(POINTS + 1)
	var k := 0
	for i in range(POINTS, -1, -1):
		path[i] = middle + _ring(i + first, loop) * WIDER[k]
		k = from[i - 1][k] if i > 0 else 0
	return path


func _is_open(at: Vector2) -> bool:
	var there := Vector3(at.x, land.height_at(at.x, at.y), at.y)
	return land.touching(there, ASIDE + 0.8) == Vector4.ZERO


## Not a perfect ring: paths wander a little.
func _ring(i: int, loop: Vector2) -> Vector2:
	var a := i * TAU / POINTS
	return Vector2(cos(a), sin(a)) * (loop + Vector2.ONE * 2.5 * sin(a * 3.0))
