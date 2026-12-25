class_name Bridge
extends Node3D
## A rope bridge that hangs through under your weight, rolls away from your steps as waves and
## swings in the wind. The planks are a row of weights joined by stretched rope.

const LINKS := 33  # as in rope.gdshader
const PLANK := 0.75
const PULL := 900.0  # how hard a weight is drawn level with its neighbours
const HOLD := 9.0  # how hard the hand ropes pull it back
const CALM := 1.1
const LOAD := 46.0
const NEAR := 160.0

var deck: Land.Deck
var rider: Rider

var _down := PackedFloat32Array()
var _down_speed := PackedFloat32Array()
var _side := Spring.new(2.6, 0.12)  # there and back in two and a half seconds
var _time := 0.0
var _planks: MultiMesh
var _places: Array[Transform3D] = []
var _rope: ShaderMaterial
var _last_foot := 0.0
## How far every link hangs down and out: at the last movement step, and at the one before.
var _bend := PackedVector2Array()
var _bend_before := PackedVector2Array()
var _is_near := false


func _ready() -> void:
	_down.resize(LINKS)
	_down_speed.resize(LINKS)
	_bend.resize(LINKS)
	_bend_before.resize(LINKS)
	deck.dip = _down
	var across := Vector3.RIGHT.rotated(Vector3.UP, deck.yaw)
	var count := int(deck.half.y * 2.0 / PLANK)
	var lines: Array[PackedVector3Array] = [
		PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()
	]
	var random := RandomNumberGenerator.new()
	random.seed = int(deck.centre.z * 10.0)
	for i in count + 1:
		var z := (float(i) / count * 2.0 - 1.0) * deck.half.y * 0.999
		var at := deck.centre + Vector3(0.0, 0.0, z).rotated(Vector3.UP, deck.yaw)
		at.y = deck.height(at) - 0.07
		var crooked := Basis(Vector3.UP, deck.yaw + random.randfn(0.0, 0.02))
		_places.append(Transform3D(crooked * Basis(Vector3.BACK, random.randfn(0.0, 0.02)), at))
		# The hand ropes sag less than the floor, so they come closer to it at the ends.
		var high := 1.32 + 0.22 * (z / deck.half.y) ** 2
		for k in 4:
			var out := across * (1.52 if k % 2 == 0 else -1.52)
			lines[k].append(at + out + Vector3.UP * (high if k > 1 else 0.0))
	_planks = Kit.many(self, "plank", _places).multimesh
	var ropes := Cable.new()
	for k in 4:
		ropes.add(lines[k], 0.055 if k < 2 else 0.042)
	for i in range(1, count, 2):
		var t := float(i) / count
		for k in 2:
			ropes.add([lines[k][i], lines[k + 2][i]], 0.018, t, t, 3)
			if i + 2 < count:
				ropes.add([lines[k][i], lines[k + 2][i + 2]], 0.014, t, t + 2.0 / count, 3)
	_rope = ShaderMaterial.new()
	_rope.shader = preload("res://mountain/places/rope.gdshader")
	_rope.set_shader_parameter("across", across)
	add_child(ropes.node(Color.WHITE, _rope))
	var posts: Array[Transform3D] = []
	for i: int in [0, count]:
		for k: int in [0, 1]:
			posts.append(Transform3D(Basis(Vector3.UP, deck.yaw), lines[k][i]))
	Kit.many(self, "bridge_post", posts)


func _physics_process(delta: float) -> void:
	_is_near = rider.position.distance_to(deck.centre) < deck.half.y + NEAR
	if not _is_near:
		return
	var p := (rider.position - deck.centre).rotated(Vector3.UP, -deck.yaw)
	var is_on := absf(p.x) < deck.half.x and absf(p.z) < deck.half.y
	is_on = is_on and rider.position.y < deck.height(rider.position) + 0.5
	is_on = is_on and rider.position.y > deck.height(rider.position) - deck.step
	var spot := (p.z / deck.half.y * 0.5 + 0.5) * (LINKS - 1)
	_time += delta
	# Steps push harder than standing still.
	var stamp := 1.0 + sin(_time * 13.0) * 0.5 * clampf(rider.speed() / 4.0, 0.0, 1.0)
	_sink(delta, spot if is_on else -9.0, LOAD * stamp)
	var push := Vector3((sin(_time * 0.7) + sin(_time * 1.9 + 1.0) * 0.4) * 0.35, 0.0, 0.0)
	if is_on:
		push.x += (
			(deck.out(p.z) - p.x) * 0.9
			+ sin(_time * 6.5) * 0.35 * clampf(rider.speed() / 4.0, 0.0, 1.0)
		)
	var before := deck.out(p.z)
	_side.step(delta, push)
	deck.swing = _side.at.x
	if is_on:  # it takes you along
		var across := Vector3.RIGHT.rotated(Vector3.UP, deck.yaw)
		rider.position += across * (deck.out(p.z) - before)
	_bend_before = _bend.duplicate()
	for i in LINKS:
		_bend[i] = Vector2(_down[i], _side.at.x * sin(PI * i / (LINKS - 1)))


## Drawn between two movement steps, like the rider, so it sways evenly on every screen.
func _process(_delta: float) -> void:
	if _is_near:
		_show(Engine.get_physics_interpolation_fraction())


func _sink(delta: float, spot: float, weight: float) -> void:
	const STEPS := 3
	var t := delta / STEPS
	for step in STEPS:
		for i in range(1, LINKS - 1):
			var force := (_down[i - 1] + _down[i + 1] - 2.0 * _down[i]) * PULL
			force -= _down[i] * HOLD + _down_speed[i] * CALM
			force += weight * maxf(0.0, 1.0 - absf(spot - i))
			_down_speed[i] += force * t
		for i in range(1, LINKS - 1):
			_down[i] = clampf(_down[i] + _down_speed[i] * t, -0.6, 0.9)
	deck.dip = _down


func _show(part: float) -> void:
	var across := Vector3.RIGHT.rotated(Vector3.UP, deck.yaw)
	var bend := PackedVector2Array()
	for i in LINKS:
		bend.append(_bend_before[i].lerp(_bend[i], part))
	_rope.set_shader_parameter("bend", bend)
	for i in _places.size():
		var k := float(i) / (_places.size() - 1) * (LINKS - 1)
		var j := mini(int(k), LINKS - 2)
		var b := bend[j].lerp(bend[j + 1], k - j)
		var place := _places[i]
		place.origin += across * b.y + Vector3.DOWN * b.x
		place.basis = place.basis * Basis(Vector3.BACK, -b.y * Land.Deck.ROLL)
		_planks.set_instance_transform(i, place)
