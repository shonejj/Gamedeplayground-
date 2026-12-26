class_name Crowd
extends Node3D
## Everyone else on the mountain: skiers on the runs, skaters, people at stations, paragliders.

## Somebody went down here, moving like this.
signal knocked(at: Vector3, push: Vector3)
## Two palms have met here.
signal clapped(at: Vector3)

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
const SKIERS_PER_KM := 14.0
const GREETING := 4.2
const BODY := 0.95  # how close the middles of two people can get
const SKATERS := Vector3i(9, 6, 3)  # round the rink, around the lake, in the middle
const CLOSE := 70.0  # closer than this to the player, people meet them
const GROUPS := 6  # those out of sight take turns; everyone in the picture moves in every picture
# Where people can stand on the terraces of the two kinds of station, seen from the middle of
# the deck, and what is in the way there: the lodge and the tables (tools/world/make_kit.py).
const TERRACE_BIG := Rect2(3.6, -11.0, 9.2, 22.0)
const TERRACE_SMALL := Rect2(5.2, -7.2, 3.6, 14.4)
const FURNITURE_BIG: Array[Rect2] = [Rect2(4.2, -11.2, 9.4, 7.0), Rect2(8.6, 3.2, 3.4, 8.3)]
const FURNITURE_SMALL: Array[Rect2] = [Rect2(5.7, -7.2, 3.5, 3.0)]
const PUPILS := 5
const BIG_JUMP := 1.15  # seconds in the air that people cheer for
const LANES := 14  # how many skiers can leave tracks at the same time

@export var land: Land
@export var rider: Rider
@export var marks: SnowMarks
@export var body: RiderBody

var nearest := Vector3.INF  # the skier closest to the player
var five: HighFive

var _skiers: Array[Skier] = []
var _idlers := Idlers.new()
var _flyers: Array[Flyer] = []
var _throng := Throng.new()
var _sledges: MultiMesh
var _scenes: Scenes
var _air := 0.0  # seconds since the player took off
var _time := 0.0
var _turn := 0  # which group of people out of sight moves now
var _free_lanes: Array[int] = []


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
	_add_skaters(random)
	five = HighFive.new(land, rider, body)
	five.clapped.connect(_on_clapped)
	rider.landed.connect(_on_landed)
	_scenes = Scenes.new()
	_scenes.land = land
	_scenes.rider = rider
	_scenes.idlers = _idlers
	add_child(_scenes)
	_idlers.five = five
	_idlers.land = land
	_idlers.rider = rider
	_add_idlers(random)
	_add_flyers(random)
	_free_lanes.assign(range(LANES))
	add_child(_throng)
	# Skiers and skaters come first in the throng, then flyers.
	_throng.setup(tints(_skiers.size() + _flyers.size(), random), random)
	for i in _skiers.size():
		_skiers[i].style = _throng.style(i)
	add_child(_idlers)
	_idlers.setup(random)
	_idlers.knocked.connect(knocked.emit)
	var strollers := Strollers.new()
	strollers.land = land
	strollers.rider = rider
	add_child(strollers)
	strollers.setup(random)


## Up to where people are drawn with the good model.
func set_near(near: float) -> void:
	Throng.near = near
	_idlers.set_near(near)


## A snowball comes flying. Returns whether it hit somebody who stands around.
func throw_at(at: Vector3, way: Vector3) -> bool:
	return _idlers.struck(at, way)


func count() -> int:
	return _skiers.size() + _idlers.people.size() + _flyers.size()


func _process(delta: float) -> void:
	_time += delta
	People.clock = _time
	var head := rider.visible_position + Vector3.UP * 2.0
	People.material(true).set_shader_parameter("player", head)
	_air = _air + delta if rider.state == Rider.State.AIR else 0.0
	_turn = (_turn + 1) % GROUPS
	_throng.begin()
	nearest = Vector3.INF
	var closest := INF
	var me := rider.position
	for i in _skiers.size():
		var skier := _skiers[i]
		var away := skier.place.origin.distance_squared_to(me)
		var is_close := away < CLOSE * CLOSE
		if is_close or skier.is_seen:
			skier.move(_time - skier.clock, land, rider)
			skier.clock = _time
			if is_close:
				_meet(skier, delta)
			if is_close or skier.lane >= 0:
				_leave_tracks(skier)
			skier.is_seen = _throng.level_of(skier.place.origin) >= 0
		elif i % GROUPS == _turn:
			skier.pass_by(_time - skier.clock, land)
			skier.clock = _time
			skier.is_seen = _throng.level_of(skier.place.origin) >= 0
			if skier.lane >= 0:
				_leave_tracks(skier)
		if away < closest:
			closest = away
			nearest = skier.place.origin
		if skier.is_seen:
			_throng.put(i, skier.place, skier.pose())
		if skier is Sledger and skier.clock == _time:
			var bigger := skier.place.scaled_local(Vector3.ONE * People.SIZE)
			_sledges.set_instance_transform(skier.number, bigger)
	var n := _skiers.size()
	for flyer in _flyers:
		_fly(n, flyer)
		n += 1
	_throng.finish()
	five.advance(delta)


## People close to a place clap and cheer. much: 0 to 1. Returns how many.
func cheer(at: Vector3, much: float) -> int:
	for skier in _skiers:
		if skier.greeted <= 0.0 and skier.place.origin.distance_squared_to(at) < 900.0:
			skier.greet()
	return _idlers.cheer(at, much)


## Somebody who can clap hands or help, not further away than this, or null.
func nearest_friendly(at: Vector3, reach: float) -> Idlers.Person:
	return _idlers.nearest_friendly(at, reach)


func _on_landed(_hard: float) -> void:
	if _air > BIG_JUMP:
		cheer(rider.position, clampf(_air - 0.8, 0.0, 1.0))


func _on_clapped(at: Vector3) -> void:
	rider.combo.add("High Five", 150)
	Soundscape.hit("clap", at, 0.8)
	clapped.emit(at)


func _fly(n: int, flyer: Flyer) -> void:
	var a := _time * flyer.pace + flyer.phase
	var at := (
		flyer.centre + Vector3(cos(a) * flyer.size.x, sin(a * 0.7) * 9.0, sin(a) * flyer.size.y)
	)
	var way := Vector3(-sin(a) * flyer.size.x, 0.0, cos(a) * flyer.size.y) * signf(flyer.pace)
	var lies := Basis(
		Vector3.BACK, 0.30 * -signf(flyer.pace) + sin(_time * 0.9 + flyer.phase) * 0.05
	)
	flyer.node.transform = Transform3D(Basis.looking_at(way) * lies, at)
	var below := flyer.node.transform.translated_local(Vector3.DOWN * 1.35 * People.SIZE)
	var t := _time * 0.2 + flyer.phase
	_throng.put(n, below, People.moment("hang", t, _throng.style(n)))


## A wave when passing close by, a push when touching, a fall when it was fast.
func _meet(skier: Skier, delta: float) -> void:
	var out := rider.position - skier.place.origin
	if absf(out.y) > 2.0 or out.length_squared() > 100.0:
		return
	out.y = 0.0
	var coming := (rider.velocity - skier.velocity) * Vector3(1.0, 0.0, 1.0)
	# Between two pictures fast people move further than they are wide.
	var when := clampf(out.dot(coming) / maxf(coming.length_squared(), 0.01), 0.0, delta)
	var nearly := out - coming * when
	if (
		nearly.length() < BODY * (0.8 if skier.five else 1.0)
		and skier.is_up()
		and rider.can_be_touched()
	):
		var away := nearly.normalized() if nearly.length() > 0.01 else skier.place.basis.x
		var hard := -coming.dot(away)
		var theirs := skier.velocity.dot(away)
		skier.greeted = 6.0
		if skier.hit(away, maxf(hard, 0.0)):
			knocked.emit(skier.place.origin, skier.velocity)
		rider.meet(away, theirs, maxf(BODY - out.length(), 0.0))
	elif skier.greeted <= 0.0 and skier.act == Skier.Act.SKI and not five.is_with(skier):
		var at := skier.place.origin
		var is_friendly := skier is not Sledger and skier.moves[0] not in ["board_carve", "plough"]
		if is_friendly and five.can_begin(false) and five.suits(at, skier.velocity, 0.7):
			five.offer(skier, skier.moves[0], skier.rhythm())
			skier.five = five
		elif out.length() < GREETING:
			skier.greet()


## Only close to the rider: nobody sees the others.
func _leave_tracks(skier: Skier) -> void:
	var place := skier.place
	var is_near := place.origin.distance_squared_to(rider.position) < 65.0 * 65.0
	if is_near and skier.lane < 0 and not _free_lanes.is_empty():
		skier.lane = _free_lanes.pop_back()
	if skier.lane < 0:
		return
	var lane := 3 + skier.lane * 2
	if not is_near:
		_free_lanes.append(skier.lane)
		skier.lane = -1
	var on_board := skier.moves == Skier.ON_BOARD
	for k in 2:
		if not is_near or not skier.is_up() or (on_board and k == 1):
			marks.lift(lane + k)
			continue
		var side := place.basis.x.normalized()
		var at := place.origin + side * (0.0 if on_board else k * 0.44 - 0.22)
		var wide := 0.07 if skier is Skater else (0.24 if on_board else 0.17)
		marks.line(lane + k, at - side * wide, at + side * wide, 0.30, 0.35)


static func tints(count: int, random: RandomNumberGenerator) -> Array[Color]:
	var out: Array[Color] = []
	for i in count:
		out.append(JACKETS[random.randi() % JACKETS.size()])
	return out


func _add_skiers(random: RandomNumberGenerator) -> void:
	var sledges: Array[Transform3D] = []
	for run: Array in Land.places.runs.values():
		var points := PackedVector3Array()
		for p: Array in run:
			points.append(Land.vec(p))
		if points[0].y - points[-1].y < 40.0:
			continue  # too flat to ski
		var line := SkiLine.new(points)
		for i in int(line.length / 1000.0 * SKIERS_PER_KM):
			var on_sledge := i % 9 == 4
			var skier := Sledger.new() if on_sledge else Skier.new()
			if i % 3 == 0:
				skier.moves = Skier.ON_BOARD
			skier.line = line
			skier.along = random.randf() * line.length
			skier.pace = random.randf_range(6.5, 12.5)
			skier.sway = random.randf_range(2.0, 8.0)
			skier.phase = random.randf() * TAU
			_skiers.append(skier)
			if on_sledge:
				skier.pace *= 0.8
				skier.sway *= 0.5
				skier.number = sledges.size()
				sledges.append(Transform3D())
	_add_school(random)
	_sledges = Kit.many(self, "sledge", sledges, "sky").multimesh
	(get_child(-1) as MultiMeshInstance3D).custom_aabb = Throng.WORLD


## Small children in a snake behind their teacher, on the flattest of the runs.
func _add_school(random: RandomNumberGenerator) -> void:
	var line: SkiLine
	var least := INF
	for skier in _skiers:
		if skier.line == line:
			continue
		var top := skier.line.at(0.0, 0.0, 0.0, 0.0)[0]
		var end := skier.line.at(skier.line.length, 0.0, 0.0, 0.0)[0]
		var drop := land.height_at(top.x, top.z) - land.height_at(end.x, end.z)
		if drop / skier.line.length < least:
			least = drop / skier.line.length
			line = skier.line
	var teacher := Skier.new()
	var phase := random.randf() * TAU
	for i in PUPILS + 1:
		var one := teacher if i == 0 else Skier.new()
		one.line = line
		one.phase = phase
		one.along = line.length * 0.3 - i * 3.4
		one.pace = 4.2
		one.sway = 5.0
		if i > 0:
			one.moves = Skier.IN_PLOUGH
			one.tall = 0.62 + 0.05 * (i % 3)
			one.leader = teacher
			one.behind = i * 3.4
		_skiers.append(one)


## Most go round the rink, all the same way. Others do the whole lake, and a few practise figures.
func _add_skaters(random: RandomNumberGenerator) -> void:
	var rink := land.ovals[0]
	var trail: Array = Land.places.ice.trail
	var around := Loop.ellipse(Vector2(trail[0], trail[1]), Vector2(trail[2], trail[3]))
	for i in SKATERS.x + SKATERS.y + SKATERS.z:
		var skater := Skater.new()
		skater.pace = random.randf_range(3.2, 6.4)
		skater.side = 0.5
		if i < SKATERS.x:
			skater.loop = Loop.inside(rink, 2.4 + i % 5 * 1.7)
		elif i < SKATERS.x + SKATERS.y:
			skater.loop = around
			skater.pace += 1.5
			skater.side = 1.2
		else:
			var k := i - SKATERS.x - SKATERS.y
			var middle := Vector2(rink.middle.x + (k - 1) * 11.0, rink.middle.z)
			skater.loop = Loop.ellipse(middle, Vector2(4.0, 3.0))
			skater.pace = 2.6
			skater.side = 0.0
			skater.rests = 7.0 + k * 2.6
		skater.along = random.randf() * skater.loop.length
		skater.phase = random.randf()
		skater.beat = 0.24 + skater.pace * 0.055
		_skiers.append(skater)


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
			is_free = is_free and _is_clear(deck.centre + p.rotated(Vector3.UP, deck.yaw))
			if taken.size() < (16 if is_big else 9) and is_free and _has_room(p, taken, 1.3):
				taken.append(p)
				var at := deck.centre + p.rotated(Vector3.UP, deck.yaw)
				_stand(at, random.randf() * TAU, ["stand", "ready", "stand"][i % 3], random)
		# More of them gather in the snow at the foot of the stairs.
		var door := (
			deck.centre + Vector3(deck.half.x + 13.0, 0.0, 0.0).rotated(Vector3.UP, deck.yaw)
		)
		_scenes.put_some(door, 14.0, 2, random)
		_gather(door, 10.0, 7, random)
	# Somebody on most benches, and at the tables.
	for seat in land.seats:
		if random.randf() < 0.8:
			_idlers.add(seat, "bench", random.randf())
	# A few snowboarders have a rest at the edge of the runs.
	for run: Array in Land.places.runs.values():
		for i in range(9, run.size() - 6, 23):
			var across := (Land.vec(run[i + 1]) - Land.vec(run[i])).cross(Vector3.UP).normalized()
			var at := Land.vec(run[i]) + across * (11.0 if i % 2 else -11.0)
			at.y = land.height_at(at.x, at.z)
			var up := land.normal_at(at.x, at.z, 2.0)
			var is_steep := up.y < 0.985 and up.y > 0.80
			if is_steep and not land.is_ice(at) and land.touching(at, 1.5) == Vector4.ZERO:
				# They look down the slope, so the board lies across it.
				var way := Vector3(up.z, 0.0, -up.x)
				_idlers.add(Transform3D(Skier.facing(way, up), at), "board_sit", i * 0.37)
	# Small groups in the village and by the flags.
	var fir := Land.vec(Land.places.square_fir)
	var lake: Array = Land.places.pads.lakeside
	var groups: Array[Vector3] = [
		fir + Vector3(7, 0, 5), fir + Vector3(-13, 0, -8), Vector3(lake[0] - 6.0, 0, lake[2] + 6.0)
	]
	_scenes.put_some(fir + Vector3(0, 0, -14), 30.0, 5, random)
	_gather(fir + Vector3(0, 0, -14), 24.0, 7, random)
	for flag: Dictionary in Land.places.flags:
		groups.append(Land.vec(flag.p) + Vector3(6, 0, 5))
	for middle in groups:
		var turn := random.randf() * TAU
		var many := random.randi_range(1, 4)
		for i in many:
			var a := turn + i * TAU / many
			var at := middle + Vector3(cos(a), 0.0, sin(a)) * (1.0 if many > 1 else 0.0)
			at.y = land.height_at(at.x, at.z)
			if _is_clear(at) and _idlers.is_empty_at(at, 0.9):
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
			or not _is_clear(spot, 1.2)
			or land.deck_at(spot + Vector3.UP * 4.0) != null
			or not _has_room(spot, taken, 2.6)
			or not _idlers.is_empty_at(spot, 2.2)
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


## Whether somebody can stand here: not in a wall or a tree, nor where others want to pass.
func _is_clear(at: Vector3, room := 0.5) -> bool:
	return land.touching(at, room) == Vector4.ZERO and land.ways.is_free(at, 0.3)


func _has_room(at: Vector3, taken: Array[Vector3], room: float) -> bool:
	return taken.all(func(other: Vector3) -> bool: return other.distance_to(at) > room)


func _stand(at: Vector3, yaw: float, move: String, random: RandomNumberGenerator) -> void:
	_idlers.add(Transform3D(Basis(Vector3.UP, yaw), at), move, random.randf())


func _add_flyers(random: RandomNumberGenerator) -> void:
	var middles: Array[Vector3] = [
		Vector3(240, 0, -420),
		Vector3(-660, 0, -120),
		Vector3(660, 0, 440),
		Vector3(-160, 0, 560),
		Vector3(-1100, 0, 560),
		Vector3(1040, 0, -760),
		Vector3(-160, 0, -560),
		Vector3(-1400, 0, -240),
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
