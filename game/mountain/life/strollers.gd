class_name Strollers
extends Node3D
## People out for a walk around the village and the valley station. Some pull a sledge. They make
## room for the player.

const CYCLE := 1.55  # metres for one step with each foot
const SEEN := 380.0
const ROOM := 2.6  # nobody comes closer to the player than this
const ROPE := 2.4  # from the walker to the middle of the sledge
## Where they walk: middle (a place in places.json), size of the loop, how many people.
const LOOPS: Array[Array] = [
	["village", Vector2(43.0, 31.0), 8],
	["village", Vector2(34.0, 25.0), 6],
	["base", Vector2(35.0, 33.0), 5],
]

var land: Land
var rider: Rider

var _people: Array[Stroller] = []
var _throng := Throng.new()
var _time := 0.0


class Stroller:
	var middle: Vector2
	var loop: Vector2
	var at: float  # angle on the loop
	var pace: float  # metres a second, negative the other way around
	var aside: float
	var sled: Node3D


func setup(random: RandomNumberGenerator) -> void:
	for loop: Array in LOOPS:
		var pad: Array = Land.places.pads[loop[0]]
		for i: int in loop[2]:
			var one := Stroller.new()
			one.middle = Vector2(pad[0], pad[2])
			one.loop = loop[1]
			one.at = (i + random.randf() * 0.6) * TAU / loop[2]
			one.pace = random.randf_range(1.0, 1.5) * (1.0 if random.randf() < 0.6 else -1.0)
			one.aside = random.randf_range(-2.0, 2.0)
			if i % 3 == 0:
				one.sled = Kit.put(self, "sled")
			_people.append(one)
	add_child(_throng)
	_throng.setup(Crowd.tints(_people.size(), random), random)


func _process(delta: float) -> void:
	_time += delta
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
	one.at = wrapf(one.at + one.pace * delta / _reach(one), 0.0, TAU)
	var at := _spot(one, one.at)
	var ahead := _spot(one, one.at + signf(one.pace) * 0.02)
	var way := (ahead - at) * Vector3(1, 0, 1)
	var off := (at - rider.position) * Vector3(1, 0, 1)
	if off.length() < ROOM:
		at += off.normalized() * (ROOM - off.length())
		at.y = land.height_at(at.x, at.z)
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	var phase := _time * absf(one.pace) / CYCLE + i * 0.37
	_throng.put(i, Transform3D(turn, at), People.moment("walk", phase, _throng.style(i)))
	if one.sled:
		var behind := _spot(one, one.at - signf(one.pace) * ROPE / _reach(one))
		one.sled.position = behind
		one.sled.look_at(at * Vector3(1, 0, 1) + Vector3.UP * at.y, Vector3.UP)


## How far it is to walk for each radian, about.
func _reach(one: Stroller) -> float:
	return (one.loop.x + one.loop.y) / 2.0


func _spot(one: Stroller, a: float) -> Vector3:
	# Not a perfect ring: paths wander a little.
	var out := one.loop + Vector2.ONE * (one.aside + 2.5 * sin(a * 3.0 + one.aside))
	var x := one.middle.x + cos(a) * out.x
	var z := one.middle.y + sin(a) * out.y
	return Vector3(x, land.height_at(x, z), z)
