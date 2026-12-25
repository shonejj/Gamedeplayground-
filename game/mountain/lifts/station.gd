class_name Station
extends RefCounted
## What is where at a stop of a lift, seen from the middle of the station: x towards the terrace and
## the stairs, -z uphill. The models are in tools/world/kit_lifts.py.

const HALLS: Array[String] = ["base", "highdeck"]  # these have the big one
const DECK := 2.2  # height of the platform
const STAIRS := 5.2  # how far they reach out
const RAIL := 1.25
## The middle of the big wheel behind the middle of the first and the last station.
const WHEEL_BIG := 6.0
const WHEEL_SMALL := 2.4

var place: Transform3D
var is_big: bool
var left: float
var right: float
var half: float


func _init(stop: String, yaw: float) -> void:
	var pad: Array = Land.places.pads[stop]
	place = Transform3D(Basis(Vector3.UP, yaw), Vector3(pad[0], pad[1], pad[2]))
	is_big = stop in HALLS
	left = 9.0 if is_big else 8.0
	right = 18.0 if is_big else 11.0
	half = 12.0 if is_big else 8.0


func wheel() -> float:
	return WHEEL_BIG if is_big else WHEEL_SMALL


## A spot on the platform.
func on_deck(x: float, z: float) -> Vector3:
	return place * Vector3(x, DECK, z)


func seen_from(at: Vector3) -> Vector3:
	return place.affine_inverse() * at


func is_on_deck(at: Vector3) -> bool:
	var p := seen_from(at)
	return (
		p.y > DECK - 1.0 and p.y < DECK + 3.0 and p.x > -left and p.x < right and absf(p.z) < half
	)


## Everything solid. The stairs and the way of the cars stay open.
func add_solids(land: Land) -> void:
	var walls := land.solids
	walls.add(place, Vector3(-left, -4.0, -half), Vector3(right, DECK - 0.5, half), "platform")
	land.ways.add(place, Vector3(5.6, 0.0, -1.2), Vector3(right + STAIRS, 6.0, 1.2), "way in")
	land.ways.add(place, Vector3(right, 0.0, -3.4), Vector3(right + 10.0, 6.0, 3.4), "stairs")
	land.ways.add(place, Vector3(-6.0, 0.0, -half), Vector3(6.0, 9.0, half), "cars")
	var top := DECK + RAIL
	var inner := 7.6 if is_big else 6.6
	for z: float in [-half + 0.1, half - 0.1]:
		_rail(walls, Vector2(inner, z), Vector2(right, z), top)
		if is_big:
			_rail(walls, Vector2(-left, z), Vector2(-6.4, z), top)
	_rail(walls, Vector2(-left + 0.1, -half), Vector2(-left + 0.1, half), top)
	for s: float in [-1.0, 1.0]:
		_rail(walls, Vector2(right - 0.1, s * 3.6), Vector2(right - 0.1, s * half), top)
		_rail(walls, Vector2(right, s * 3.5), Vector2(right + STAIRS * 0.5, s * 3.5), top)
		_rail(walls, Vector2(right + STAIRS * 0.5, s * 3.5), Vector2(right + STAIRS, s * 3.5), 1.9)
	var high := DECK + 2.3
	if is_big:
		for x: float in [-7.0, 7.0]:
			for z: float in [-9.8, -5.9, -2.0, 2.0, 5.9, 9.8]:
				_block(walls, Vector2(x, z), Vector2(0.48, 0.48), 6.0)
		_block(walls, Vector2(-7.35, 3.95), Vector2(1.0, 1.45), high)
		var lodge := walls.add(place, Vector3(9.4, 1.0, -10.6), Vector3(17.0, 4.9, -5.0), "lodge")
		lodge.roof = Solids.Roof.GABLE
		lodge.rise = 1.62
		for s: float in [-1.55, 1.55]:
			_rail(walls, Vector2(8.0, s), Vector2(10.4, s), top)
		for z: float in [4.6, 7.4, 10.0]:
			_block(walls, Vector2(14.8, z), Vector2(1.05, 0.88), DECK + 0.8)
		var hall := walls.add(
			place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO),
			Vector3(-10.2, 7.2, -7.0),
			Vector3(10.2, 7.6, 7.0),
			"hall"
		)
		hall.roof = Solids.Roof.VAULT
		hall.rise = 6.9
	else:
		for z: float in [-2.4, 2.4]:
			_block(walls, Vector2(0.0, z), Vector2(0.55, 0.65), 7.0)
		_block(walls, Vector2(-6.75, 5.3), Vector2(0.8, 1.6), high)
		for s: float in [-1.55, 1.55]:
			_rail(walls, Vector2(7.4, s), Vector2(9.2, s), top)
		_block(walls, Vector2(8.9, -5.6), Vector2(1.05, 0.88), DECK + 0.8)
		var hall := walls.add(
			place * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO),
			Vector3(-7.4, 8.4, -6.0),
			Vector3(7.4, 8.8, 6.0),
			"hall"
		)
		hall.roof = Solids.Roof.VAULT
		hall.rise = 3.5


func _rail(walls: Solids, a: Vector2, b: Vector2, top: float) -> void:
	var from := Vector3(minf(a.x, b.x) - 0.1, 0.0, minf(a.y, b.y) - 0.1)
	walls.add(place, from, Vector3(maxf(a.x, b.x) + 0.1, top, maxf(a.y, b.y) + 0.1), "railing")


func _block(walls: Solids, at: Vector2, half_size: Vector2, top: float) -> void:
	var from := Vector3(at.x - half_size.x, 0.0, at.y - half_size.y)
	walls.add(place, from, Vector3(at.x + half_size.x, top, at.y + half_size.y), "station")


## From anywhere around the station to the place where people wait for a car: along its outside to
## the stairs, up, and between the barriers. Later points are nearer to the car.
func way_in(from: Vector3, spot: Vector2) -> Array[Vector3]:
	var p := seen_from(from)
	var points: Array[Vector2] = []
	var foot := right + STAIRS + 1.4
	var is_up := p.y > DECK - 1.0 and p.x < right + 1.5 and absf(p.z) < half + 0.5
	if not is_up:
		var s := signf(p.z) if p.z != 0.0 else 1.0
		var out := half + 2.2
		if p.x < right + 1.0:
			if p.x < -left + 1.0 and absf(p.z) < out:
				points.append(Vector2(-left - 2.2, s * out))
			points.append(Vector2(right + 1.5, s * out))
		if p.x < foot + 1.0 or absf(p.z) > 5.0:
			points.append(Vector2(foot + 1.0, signf(s) * minf(absf(p.z), 5.0)))
		points.append(Vector2(foot, 0.0))
	elif is_big and p.z < -4.6 and p.x > 9.0:
		points.append(Vector2(right - 0.8, -4.2))  # around the lodge
	if not is_up or p.x > (10.6 if is_big else 9.4):
		points.append(Vector2(11.4 if is_big else 10.0, 0.0))
	elif absf(p.z) > 1.3 and p.x > 6.3:
		# Around the barriers, and between the posts of the hall.
		var s := signf(p.z)
		points.append(Vector2(7.0, s * 3.95) if is_big else Vector2(6.6, s * 2.4))
		points.append(Vector2(5.8, s * 3.0 if is_big else s * 1.5))
	if spot.x < 0.0:
		# To the other side, across the lanes, close to where the cars leave.
		points.append(Vector2(5.9, 1.6 - half))
		points.append(Vector2(-5.9, 1.6 - half))
	points.append(spot)
	var path: Array[Vector3] = []
	for point in points:
		path.append(on_deck(point.x, point.y))
	return path
