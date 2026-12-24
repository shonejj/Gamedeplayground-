class_name Crowd
extends Node3D
## Everyone else on the mountain: skiers on the runs, skaters, people at stations, paragliders.

const JACKETS: Array[Color] = [
	Color("d9573f"),
	Color("3b6fd1"),
	Color("f0b429"),
	Color("2fa39b"),
	Color("8a5bb5"),
	Color("e88aa0"),
	Color("4f9d5c"),
	Color("f2efe6"),
]
const SKIERS_PER_KM := 24.0
const GREETING := 4.2
const WIGGLE := 0.085  # radians of a turn for each metre downhill
const SKATERS := 16
const FAR_OFF := 260.0  # beyond this, people move more simply
# Where people can stand on the terraces of the two kinds of station, seen from the middle of
# the deck, and what is in the way there: the lodge and the tables (tools/world/make_kit.py).
const TERRACE_BIG := Rect2(3.6, -11.0, 9.2, 22.0)
const TERRACE_SMALL := Rect2(5.2, -7.2, 3.6, 14.4)
const FURNITURE_BIG: Array[Rect2] = [Rect2(4.2, -11.2, 9.4, 7.0), Rect2(8.6, 3.2, 3.4, 8.3)]
const FURNITURE_SMALL: Array[Rect2] = [Rect2(5.7, -7.2, 3.5, 3.0)]
const LANES := 14  # how many skiers can leave tracks at the same time

@export var land: Land
@export var rider: Rider
@export var marks: SnowMarks

var nearest := Vector3.INF  # the skier closest to the player

var _skiers: Array[Skier] = []
var _idlers: Array[Idler] = []
var _flyers: Array[Flyer] = []
var _throng := Throng.new()
var _free_lanes: Array[int] = []


class Skier:
	var run: PackedVector3Array
	var length: float
	var along: float
	var pace: float
	var sway: float
	var phase: float
	var hop := 0.0
	var greeted := 0.0
	var lane := -1  # where its tracks are drawn, or -1


class Idler:
	var place: Transform3D
	var move: String
	var pace: float
	var phase: float


class Flyer:
	var centre: Vector3
	var size: Vector2
	var pace: float
	var phase: float
	var node: Node3D


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	_add_skiers(random)
	_add_idlers(random)
	_add_flyers(random)
	_free_lanes.assign(range(LANES))
	add_child(_throng)
	_throng.setup(_tints(count(), random), random)


## Skiers come first in the throng, then idlers, skaters and flyers.
func count() -> int:
	return _skiers.size() + _idlers.size() + SKATERS + _flyers.size()


func _process(delta: float) -> void:
	var time := Time.get_ticks_msec() * 0.001
	var n := 0
	_throng.begin()
	nearest = Vector3.INF
	for skier in _skiers:
		var place := _move_skier(skier, delta)
		if (
			place.origin.distance_squared_to(rider.position)
			< nearest.distance_squared_to(rider.position)
		):
			nearest = place.origin
		_throng.put(n, place, "carve", (skier.along * WIGGLE + skier.phase) / TAU)
		_leave_tracks(skier, place)
		n += 1
	for idler in _idlers:
		_throng.put(n, idler.place, idler.move, time * idler.pace + idler.phase)
		n += 1
	var lake: Array = Land.places.lake
	for i in SKATERS:
		var way := 1.0 if i % 2 else -1.0
		var a := way * time * (0.10 + i * 0.012) + i * 1.9
		var out := 0.42 + 0.09 * sin(time * 0.3 + i * 2.0) + 0.03 * i
		var at := Vector3(
			lake[0] + 60.0 + cos(a) * 90.0 * out, 0.0, lake[1] - 28.0 + sin(a) * 70.0 * out
		)
		at.y = land.height_at(at.x, at.z)
		var turn := (
			Basis(Vector3.UP, -a + (PI if way > 0.0 else 0.0)) * Basis(Vector3.BACK, 0.16 * way)
		)
		_throng.put(n, Transform3D(turn, at), "skate", time * (0.42 + i * 0.03) + i * 0.3)
		n += 1
	for flyer in _flyers:
		var a := time * flyer.pace + flyer.phase
		var at := (
			flyer.centre + Vector3(cos(a) * flyer.size.x, sin(a * 0.7) * 9.0, sin(a) * flyer.size.y)
		)
		var way := Vector3(-sin(a) * flyer.size.x, 0.0, cos(a) * flyer.size.y) * signf(flyer.pace)
		var lies := Basis(
			Vector3.BACK, 0.30 * -signf(flyer.pace) + sin(time * 0.9 + flyer.phase) * 0.05
		)
		flyer.node.transform = Transform3D(Basis.looking_at(way) * lies, at)
		var below := flyer.node.transform.translated_local(Vector3.DOWN * 1.35 * People.SIZE)
		_throng.put(n, below, "hang", time * 0.2 + flyer.phase)
		n += 1
	_throng.finish()


## Only close to the rider: nobody sees the others.
func _leave_tracks(skier: Skier, place: Transform3D) -> void:
	var is_near := place.origin.distance_squared_to(rider.position) < 65.0 * 65.0
	if is_near and skier.lane < 0 and not _free_lanes.is_empty():
		skier.lane = _free_lanes.pop_back()
	if skier.lane < 0:
		return
	var lane := 3 + skier.lane * 2
	if not is_near:
		_free_lanes.append(skier.lane)
		skier.lane = -1
	for k in 2:
		if not is_near or skier.hop > 0.0:
			marks.lift(lane + k)
			continue
		var side := place.basis.x.normalized()
		var at := place.origin + side * (k * 0.44 - 0.22)
		marks.line(lane + k, at - side * 0.17, at + side * 0.17, 0.30, 0.35)


func _move_skier(skier: Skier, delta: float) -> Transform3D:
	skier.along += skier.pace * delta
	if skier.along > skier.length - 4.0:
		skier.along = 0.0
	var k := skier.along / 12.0
	var i := mini(int(k), skier.run.size() - 2)
	var here := skier.run[i].lerp(skier.run[i + 1], k - i)
	var next := skier.run[mini(i + 1, skier.run.size() - 1)].lerp(
		skier.run[mini(i + 2, skier.run.size() - 1)], k - i
	)
	var way := ((next - here) * Vector3(1, 0, 1)).normalized()
	var swing := skier.along * WIGGLE + skier.phase
	var side := way.cross(Vector3.UP)
	var at := here + side * sin(swing) * skier.sway
	at.y = land.height_at(at.x, at.z)
	var facing := (way + side * cos(swing) * skier.sway * WIGGLE).normalized()
	# People ski in and out of view at the ends of a run instead of popping up.
	var size := clampf(minf(skier.along, skier.length - 4.0 - skier.along) / 10.0, 0.001, 1.0)
	var away := at.distance_squared_to(rider.position)
	if away > FAR_OFF * FAR_OFF:
		return Transform3D(Basis.looking_at(facing).scaled_local(Vector3.ONE * size), at)
	skier.greeted -= delta
	skier.hop = maxf(skier.hop - delta, 0.0)
	if skier.greeted <= 0.0 and away < GREETING * GREETING:
		skier.greeted = 12.0
		skier.hop = 0.6
		if rider.speed() > 7.0:
			rider.combo.add("High Five", 150)
			Sfx.play("chime")
	at.y += sin(skier.hop / 0.6 * PI) * 1.3
	var up := land.normal_at(at.x, at.z, 2.0)
	var ahead := (facing - up * facing.dot(up)).normalized()
	var turn := Basis.looking_at(ahead, up)
	return Transform3D(turn.scaled_local(Vector3.ONE * size), at)


func _tints(count: int, random: RandomNumberGenerator) -> Array[Color]:
	var out: Array[Color] = []
	for i in count:
		out.append(JACKETS[random.randi() % JACKETS.size()])
	return out


func _add_skiers(random: RandomNumberGenerator) -> void:
	for run: Array in Land.places.runs.values():
		var line := PackedVector3Array()
		for p: Array in run:
			line.append(Land.vec(p))
		var length := (line.size() - 1) * 12.0
		if line[0].y - line[-1].y < 40.0:
			continue  # too flat to ski
		for i in int(length / 1000.0 * SKIERS_PER_KM):
			var skier := Skier.new()
			skier.run = line
			skier.length = length
			skier.along = random.randf() * length
			skier.pace = random.randf_range(6.5, 12.5)
			skier.sway = random.randf_range(2.0, 8.0)
			skier.phase = random.randf() * TAU
			_skiers.append(skier)


func _add_idlers(random: RandomNumberGenerator) -> void:
	for deck in land.decks:
		if deck.is_bridge or deck.half.x < 6.0:
			continue
		var is_big := deck.half.x > 10.0
		var room := TERRACE_BIG if is_big else TERRACE_SMALL
		var full: Array[Rect2] = FURNITURE_BIG if is_big else FURNITURE_SMALL
		var taken: Array[Vector3] = []
		for i in 80:
			var spot := room.position + Vector2(random.randf(), random.randf()) * room.size
			var p := Vector3(spot.x, 0.0, spot.y)
			var is_free := full.all(func(thing: Rect2) -> bool: return not thing.has_point(spot))
			if taken.size() < (16 if is_big else 9) and is_free and _has_room(p, taken, 1.3):
				taken.append(p)
				var at := deck.centre + p.rotated(Vector3.UP, deck.yaw)
				_stand(at, random.randf() * TAU, ["stand", "ready", "stand"][i % 3], random)
		# More of them gather in the snow at the foot of the stairs.
		var door := (
			deck.centre + Vector3(deck.half.x + 13.0, 0.0, 0.0).rotated(Vector3.UP, deck.yaw)
		)
		_gather(door, 9.0, 22, random)
	# Small groups in the village and by the flags.
	var groups: Array[Vector3] = [Vector3(-60, 0, 800), Vector3(-75, 0, 790), Vector3(-436, 0, 446)]
	_gather(Vector3(-60, 0, 786), 24.0, 22, random)
	for flag: Dictionary in Land.places.flags:
		groups.append(Land.vec(flag.p) + Vector3(6, 0, 5))
	for middle in groups:
		var turn := random.randf() * TAU
		var many := random.randi_range(1, 4)
		for i in many:
			var a := turn + i * TAU / many
			var at := middle + Vector3(cos(a), 0.0, sin(a)) * (1.0 if many > 1 else 0.0)
			at.y = land.height_at(at.x, at.z)
			_stand(at, PI / 2.0 - a, "talk" if many > 1 else "stand", random)


## Scatters people around a place, alone and in talking pairs, never two on one spot.
func _gather(middle: Vector3, reach: float, many: int, random: RandomNumberGenerator) -> void:
	var taken: Array[Vector3] = []
	for i in many * 3:
		var a := random.randf() * TAU
		var spot := middle + Vector3(cos(a), 0.0, sin(a)) * sqrt(random.randf()) * reach
		spot.y = land.height_at(spot.x, spot.z)
		if (
			taken.size() >= many
			or land.normal_at(spot.x, spot.z, 2.0).y < 0.93
			or land.touching(spot, 1.2) != Vector4.ZERO
			or land.deck_at(spot + Vector3.UP * 4.0) != null
			or not _has_room(spot, taken, 2.6)
		):
			continue
		taken.append(spot)
		if i % 2:
			_stand(spot, a, "ready" if i % 4 == 1 else "stand", random)
			continue
		for side: float in [-0.65, 0.65]:
			var at := spot + Vector3(cos(a), 0.0, sin(a)) * side
			at.y = land.height_at(at.x, at.z)
			_stand(at, atan2(cos(a) * side, sin(a) * side), "talk", random)


func _has_room(at: Vector3, taken: Array[Vector3], room: float) -> bool:
	return taken.all(func(other: Vector3) -> bool: return other.distance_to(at) > room)


func _stand(at: Vector3, yaw: float, move: String, random: RandomNumberGenerator) -> void:
	var idler := Idler.new()
	idler.place = Transform3D(Basis(Vector3.UP, yaw), at)
	idler.move = move
	idler.pace = random.randf_range(0.12, 0.24)
	idler.phase = random.randf()
	_idlers.append(idler)


func _add_flyers(random: RandomNumberGenerator) -> void:
	var middles: Array[Vector3] = [
		Vector3(120, 0, -160),
		Vector3(-330, 0, -60),
		Vector3(330, 0, 220),
		Vector3(-60, 0, 330),
		Vector3(-560, 0, 260),
		Vector3(520, 0, -380),
		Vector3(-120, 0, -330),
		Vector3(-700, 0, -120),
	]
	for i in middles.size():
		var flyer := Flyer.new()
		flyer.size = Vector2(random.randf_range(60, 130), random.randf_range(60, 130))
		var top := 0.0
		for k in 16:
			var a := k * TAU / 16.0
			top = maxf(
				top,
				land.height_at(
					middles[i].x + cos(a) * flyer.size.x, middles[i].z + sin(a) * flyer.size.y
				)
			)
		flyer.centre = Vector3(middles[i].x, top + random.randf_range(30, 60), middles[i].z)
		flyer.pace = 11.0 / flyer.size.length() * 1.4 * (1.0 if i % 2 else -1.0)
		flyer.phase = random.randf() * TAU
		flyer.node = Node3D.new()
		add_child(flyer.node)
		Kit.put(flyer.node, ["wing_b", "wing_c", "wing"][i % 3], "wing")
		_flyers.append(flyer)
