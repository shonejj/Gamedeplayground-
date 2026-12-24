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
const SKIERS_PER_KM := 11.0
const GREETING := 4.2

@export var land: Land
@export var rider: Rider

var _skiers: Array[Skier] = []
var _skiing: MultiMesh
var _idlers: Array[Transform3D] = []
var _idling: MultiMesh
var _skating: MultiMesh
var _flyers: Array[Flyer] = []


class Skier:
	var run: PackedVector3Array
	var length: float
	var along: float
	var pace: float
	var sway: float
	var phase: float
	var hop := 0.0
	var greeted := 0.0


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


func _process(delta: float) -> void:
	var time := Time.get_ticks_msec() * 0.001
	for i in _skiers.size():
		_skiing.set_instance_transform(i, _move_skier(_skiers[i], delta))
	for i in _idlers.size():
		var turn := sin(time * 0.5 + i * 2.1) * 0.5
		var bounce := maxf(sin(time * 3.0 + i * 1.3), 0.0) * 0.06
		_idling.set_instance_transform(
			i, _idlers[i].rotated_local(Vector3.UP, turn).translated(Vector3.UP * bounce)
		)
	var lake: Array = Land.places.lake
	for i in _skating.instance_count:
		var way := 1.0 if i % 2 else -1.0
		var a := way * time * (0.10 + i * 0.012) + i * 1.9
		var out := 0.42 + 0.09 * sin(time * 0.3 + i * 2.0) + 0.03 * i
		var at := Vector3(
			lake[0] + 60.0 + cos(a) * 90.0 * out, 0.0, lake[1] - 28.0 + sin(a) * 70.0 * out
		)
		at.y = land.height_at(at.x, at.z)
		var turn := (
			Basis(Vector3.UP, -a + (PI if way > 0.0 else 0.0)) * Basis(Vector3.BACK, 0.2 * way)
		)
		_skating.set_instance_transform(i, Transform3D(turn, at))
	for flyer in _flyers:
		var a := time * flyer.pace + flyer.phase
		var at := (
			flyer.centre + Vector3(cos(a) * flyer.size.x, sin(a * 0.7) * 9.0, sin(a) * flyer.size.y)
		)
		var way := Vector3(-sin(a) * flyer.size.x, 0.0, cos(a) * flyer.size.y) * signf(flyer.pace)
		flyer.node.transform = Transform3D(
			Basis.looking_at(way) * Basis(Vector3.BACK, 0.22 * -signf(flyer.pace)), at
		)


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
	var swing := skier.along * 0.085 + skier.phase
	var side := way.cross(Vector3.UP)
	var at := here + side * sin(swing) * skier.sway
	at.y = land.height_at(at.x, at.z)
	var facing := (way + side * cos(swing) * skier.sway * 0.085).normalized()
	skier.greeted -= delta
	skier.hop = maxf(skier.hop - delta, 0.0)
	if skier.greeted <= 0.0 and at.distance_squared_to(rider.position) < GREETING * GREETING:
		skier.greeted = 12.0
		skier.hop = 0.6
		if rider.speed() > 7.0:
			rider.combo.add("High Five", 150)
			Sfx.play("chime")
	at.y += sin(skier.hop / 0.6 * PI) * 1.3
	var up := land.normal_at(at.x, at.z, 2.0)
	var ahead := (facing - up * facing.dot(up)).normalized()
	# People ski in and out of view at the ends of a run instead of popping up.
	var size := clampf(minf(skier.along, skier.length - 4.0 - skier.along) / 10.0, 0.001, 1.0)
	var turn := Basis.looking_at(ahead, up) * Basis(Vector3.BACK, cos(swing + PI / 2.0) * 0.3)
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
	var spots: Array[Transform3D] = []
	spots.resize(_skiers.size())
	var node := Kit.many(self, "person_ski", spots, "sky", _tints(spots.size(), random))
	node.custom_aabb = AABB(Vector3(-1024, 0, -1024), Vector3(2048, 1000, 2048))
	_skiing = node.multimesh


func _add_idlers(random: RandomNumberGenerator) -> void:
	for deck in land.decks:
		if deck.is_bridge or deck.half.x < 6.0:
			continue
		for i in 4:
			var p := Vector3(
				random.randf_range(0.35, 0.85) * deck.half.x,
				0.0,
				random.randf_range(-0.8, 0.8) * deck.half.y
			)
			var at := deck.centre + p.rotated(Vector3.UP, deck.yaw)
			_idlers.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU), at))
	# Small groups in the village and by the flags.
	var groups: Array[Vector3] = [
		Vector3(-60, 0, 800), Vector3(-75, 0, 790), Vector3(-48, 0, 812), Vector3(-436, 0, 446)
	]
	for flag: Dictionary in Land.places.flags:
		groups.append(Land.vec(flag.p) + Vector3(6, 0, 5))
	for middle in groups:
		var turn := random.randf() * TAU
		var count := random.randi_range(1, 3)
		for i in count:
			var a := turn + i * TAU / count
			var at := middle + Vector3(cos(a), 0.0, sin(a)) * (1.5 if count > 1 else 0.0)
			at.y = land.height_at(at.x, at.z)
			_idlers.append(Transform3D(Basis(Vector3.UP, PI / 2.0 - a), at))
	_idling = (
		Kit.many(self, "person_stand", _idlers, "sky", _tints(_idlers.size(), random)).multimesh
	)
	var skaters: Array[Transform3D] = []
	for i in 7:
		skaters.append(
			Transform3D(Basis.IDENTITY, Land.vec([Land.places.lake[0], 112, Land.places.lake[1]]))
		)
	var node := Kit.many(self, "person_stand", skaters, "sky", _tints(7, random))
	node.custom_aabb = AABB(Vector3(-900, 90, 250), Vector3(600, 60, 500))
	_skating = node.multimesh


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
		var person := MeshInstance3D.new()
		person.mesh = Kit.mesh("person_sit")
		person.material_override = Kit.material("sky")
		person.position.y = -0.9
		flyer.node.add_child(person)
		_flyers.append(flyer)
