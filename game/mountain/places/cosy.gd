class_name Cosy
extends Node3D
## Makes places feel like home: strings of warm lights, a lit fir on the village square, tables
## under parasols, sledges by the doors, and smoke from every chimney.

const PARASOLS: Array[Color] = [Color("d8503c"), Color("e9b44c"), Color("3f7f95"), Color("f0ead9")]
const STRING := 12.0  # length of a string of lights as it is modelled
const PUFFS := 9  # for each chimney; the shader counts on it
const WARM := Color(1.0, 0.70, 0.32)
## Top of the chimney of each kind of house, and of the lodge on a big station.
const CHIMNEYS: Array[Vector3] = [
	Vector3(-1.9, 7.4, -1.0), Vector3(2.3, 6.6, -1.0), Vector3(1.6, 8.6, -1.0)
]
const LODGE := Vector3(15.6, 8.6, -8.8)
const RINK_LAMPS := 12
const DECK := 2.2  # height of the floor of a station

var land: Land

var _strings: Array[Transform3D] = []
var _tables: Array[Transform3D] = []
var _shades: Array[Transform3D] = []
var _sleds: Array[Transform3D] = []
var _smoke: Array[Transform3D] = []
var _glows: Array[Transform3D] = []


func _ready() -> void:
	_add_village()
	_add_terraces()
	_add_doors()
	_add_rink()
	Kit.scatter(self, "light_string", _strings, 320.0)
	Kit.scatter(self, "cafe", _tables, 400.0)
	Kit.scatter(self, "parasol", _shades, 560.0, PARASOLS)
	Kit.scatter(self, "sled", _sleds, 240.0)
	_add_smoke()
	_add_glows()


func _add_village() -> void:
	var fir := Land.vec(Land.places.square_fir)
	var size: float = Land.places.square_fir[3]
	var lights := Kit.put(self, "tree_lights")
	# The lights are made for a fir of 10 metres, and this one has 8.6 for each unit of its size.
	lights.position = fir
	lights.scale = Vector3.ONE * size * 0.86
	land.add_solid(fir, 1.4, fir.y + 9.0)
	for i in 5:
		_shine(fir + Vector3.UP * size * (2.2 + i * 1.3), 3.4 - i * 0.5)
	_shine(fir + Vector3.UP * size * 8.6, 1.8)
	var posts: Array[Vector3] = []
	for post in square_posts(land):
		posts.append(post + Vector3.UP * 4.1)
	for i in 8:
		_shine(posts[i] + Vector3.DOWN * 0.5)
		_hang(posts[i], posts[(i + 1) % 8], 0.8)
		if i % 2 == 0:
			_hang(posts[i], fir + Vector3.UP * size * 6.4, 1.1)
	for i in 4:
		var a := i * TAU / 4.0 + 0.45
		_set_table(_on_ground(fir + Vector3(cos(a) * 14.0, 0.0, sin(a) * 10.0)), a)


## Where the lamps around the village square stand: in an oval, closer in where a road passes.
static func square_posts(on: Land) -> Array[Vector3]:
	var middle := Land.vec(Land.places.square_fir)
	var posts: Array[Vector3] = []
	for i in 8:
		var a := i * TAU / 8.0
		var p := Vector3.ZERO
		for size: float in [1.0, 0.92, 0.84, 0.76, 0.68, 0.6, 0.52]:
			p = middle + Vector3(cos(a) * 21.0, 0.0, sin(a) * 15.0) * size
			if on.cover_at(p.x, p.z).r < 0.05 and on.solids.is_free(p + Vector3.UP, 0.8):
				break
		posts.append(Vector3(p.x, on.height_at(p.x, p.z), p.z))
	return posts


func _add_terraces() -> void:
	for deck in land.decks:
		if deck.is_bridge or deck.half.x < 6.0:
			continue
		var is_big := deck.half.x > 10.0
		# Models of stations begin at the lift, not at the middle of their floor.
		var off := 4.5 if is_big else 1.5
		var place := Transform3D(Basis(Vector3.UP, deck.yaw), deck.centre)
		place = place.translated_local(Vector3(-off, 0.0, 0.0))
		if is_big:
			for z: float in [4.6, 7.4, 10.0]:
				_shade(place.translated_local(Vector3(14.8, 0.0, z)), 0.85)
				_seat(place.translated_local(Vector3(14.8, 0.0, z)))
			_hang(place * Vector3(17.5, 3.85, 11.3), place * Vector3(7.9, 3.85, 11.3), 0.7)
			_hang(place * Vector3(17.5, 3.85, 11.3), place * Vector3(17.5, 3.85, -3.9), 0.6)
			_burn(place * (LODGE - Vector3.UP * DECK))
			for lamp: Vector2 in [Vector2(18, 11.3), Vector2(18, -3.9), Vector2(8.4, 11.3)]:
				_shine(place * Vector3(lamp.x, 3.5, lamp.y))
		else:
			_shade(place.translated_local(Vector3(8.9, 0.06, -5.6)), 0.95)
			_seat(place.translated_local(Vector3(8.9, 0.06, -5.6)))
			_hang(place * Vector3(10.6, 3.85, 7.3), place * Vector3(10.6, 3.85, -7.3), 0.6)
			for z: float in [-7.3, 7.3]:
				_shine(place * Vector3(11.0, 3.5, z))


## Every house has a fire going, and a sledge or a table outside.
func _add_doors() -> void:
	var i := 0
	for house: Dictionary in Land.places.houses:
		var size: float = house.size
		var turn := Basis(Vector3.UP, deg_to_rad(house.turn))
		var place := Transform3D(turn.scaled(Vector3.ONE * size), Land.vec(house.p))
		_burn(place * CHIMNEYS[i % 3])
		# To the right of the door, which is on the left of every house.
		var front := place * Vector3(2.6, 0.0, 6.6)
		var is_dry := land.cover_at(front.x, front.z).r < 0.05
		if land.normal_at(front.x, front.z, 2.0).y > 0.95 and is_dry:
			var at := _on_ground(front)
			var is_free := land.solids.is_free(at, 1.0)
			if i % 3 == 0 and land.solids.is_free(at, 2.4) and land.ways.is_free(at, 1.6):
				_set_table(at, deg_to_rad(house.turn))
			elif is_free and land.ways.is_free(at, 0.8):
				_sleds.append(Transform3D(turn * Basis(Vector3.UP, i * 0.9), at))
		i += 1


## Lamps with strings of lights around the rink, skates to borrow, and a table to rest at.
func _add_rink() -> void:
	var rink := land.ovals[0]
	var lamps: Array[Transform3D] = []
	var tops: Array[Vector3] = []
	for i in RINK_LAMPS:
		var at := _on_ground(rink.along((i + 0.5) * rink.length / RINK_LAMPS, -1.7).origin)
		lamps.append(Transform3D(Basis.IDENTITY, at))
		tops.append(at + Vector3.UP * 4.1)
		_shine(tops[i] + Vector3.DOWN * 0.5)
	for i in RINK_LAMPS:
		_hang(tops[i], tops[(i + 1) % RINK_LAMPS], 1.0)
	Kit.scatter(self, "lamp", lamps, 600.0)
	var rack := Kit.put(self, "skate_rack")
	rack.position = _on_ground(rink.middle + Vector3(44.0, 0.0, -9.0))
	rack.rotation.y = -PI / 2.0 - 0.5
	rack.visibility_range_end = 420.0
	land.add_solid(rack.position, 1.3, rack.position.y + 2.6)
	_set_table(_on_ground(rink.middle + Vector3(50.5, 0.0, -12.5)), 0.7)
	var benches: Array[Transform3D] = []
	for x: float in [-14.0, 2.0, 15.0]:
		var at := _on_ground(rink.middle + Vector3(x, 0.0, -rink.half.y - 2.6))
		benches.append(Transform3D(Basis(Vector3.UP, PI), at))
	Kit.scatter(self, "bench", benches, 260.0)
	land.seats.append_array(benches)


func _set_table(at: Vector3, turn: float) -> void:
	var place := Transform3D(Basis(Vector3.UP, turn), at)
	_tables.append(place)
	_shade(place, 1.0)
	_seat(place)
	land.add_solid(at, 0.9, at.y + 1.0)


func _shade(place: Transform3D, size: float) -> void:
	_shades.append(place * Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), Vector3.ZERO))


## Two people opposite each other at a table.
func _seat(table: Transform3D) -> void:
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
		var seat := Vector3(0.45 * side, 0.0, 0.62 * side)
		land.seats.append(table * Transform3D(turn, seat))


func _burn(chimney: Vector3) -> void:
	for i in PUFFS:
		_smoke.append(Transform3D(Basis.IDENTITY, chimney))


func _shine(lamp: Vector3, size := 1.4) -> void:
	_glows.append(Transform3D(Basis.from_scale(Vector3.ONE * size), lamp))


## A string of lights from a to b. slack: how much it sags.
func _hang(a: Vector3, b: Vector3, slack: float) -> void:
	var way := b - a
	var turn := Basis(Vector3.UP, atan2(-way.z, way.x))
	var x := way / STRING
	_strings.append(Transform3D(Basis(x, Vector3.UP * slack, turn.z), (a + b) / 2.0))


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, land.height_at(at.x, at.z), at.z)


func _add_smoke() -> void:
	var look := Soft.look(Soft.SMOKE, Color(0.60, 0.64, 0.72, 0.95))
	look.set_shader_parameter("close", Vector2(1.0, 6.0))
	look.set_shader_parameter("softness", 0.3)
	look.set_shader_parameter("dim", Color(0.60, 0.67, 0.79))
	look.set_shader_parameter("puff", Weather.PUFF)
	Soft.many(self, _smoke, look, 480.0)


## A soft shine around lamps, because browsers have no glow of their own.
func _add_glows() -> void:
	Soft.many(self, _glows, Soft.look(Soft.GLOW, Color(WARM, 0.8)), 320.0)
