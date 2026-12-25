class_name Feats
extends RefCounted
## Things worth a point when you go past them, through them or around them.

const FULL_TURN := TAU * 0.97

var rider: Rider
var land: Land

var _gates := PackedVector2Array()
var _rings := PackedVector3Array()
var _passed := {}
var _circle := 0.0  # radians turned without a break, on skates
var _circles := 0  # full ones: positive to the left
var _spins := 0
var _lap := 0.0  # radians around the lake
var _lap_before := NAN


func _init(of: Rider) -> void:
	rider = of
	land = of.land
	for flag: Array in Land.places.slalom:
		_gates.append(Vector2(flag[0], flag[2]))
	for line: Array in Land.places.rings:
		for ring: Array in line:
			_rings.append(Land.vec(ring))


func notice() -> void:
	var now := Time.get_ticks_msec()
	var at := rider.position
	var state := rider.state
	if state == Rider.State.SKI and rider.speed() > 12.0:
		var close := land.touching(at, 1.9)
		if close.z > 0.0 and close.z < 1.3 and _is_new(Vector2(close.x, close.y), now, 20000):
			rider.combo.add("Tree Whisker", 90)
	if state == Rider.State.SKI or state == Rider.State.AIR:
		for gate in _gates:
			if absf(gate.x - at.x) < 5.0 and absf(gate.y - at.z) < 5.0:
				if _is_new(gate, now, 15000):
					rider.combo.add("Flag Run", 60)
	if state == Rider.State.GLIDE or state == Rider.State.AIR:
		var middle := at + Vector3.UP * 1.5
		for ring in _rings:
			if ring.distance_squared_to(middle) < 64.0 and _is_new(ring, now, 12000):
				if state == Rider.State.GLIDE:
					rider.flight.boost(6.0)
				else:
					rider.velocity += rider.forward() * 7.0 + Vector3.UP * 5.5
				rider.combo.add("Ring", 140)
				Sfx.play("ring")


## Figures in the ice: pirouettes, and one circle to each side for an eight.
func draw_figures(delta: float) -> void:
	var skating := rider.skating
	if absf(skating.whirl) > 0.0:
		_circle = 0.0
		rider.combo.hold()
		var spins := int(skating.whirled / TAU / 3.0)
		if spins > _spins:
			rider.combo.add("Pirouette", 130)
		_spins = spins
		return
	_spins = 0
	var turned := skating.turning * delta
	if rider.speed() < 3.0 or absf(skating.turning) < 0.25 or turned * _circle < 0.0:
		_circle = 0.0
	_circle += turned
	if absf(_circle) > FULL_TURN:
		var way := int(signf(_circle))
		if _circles == -way:
			rider.combo.add("Figure Eight", 280)
			_circles = 0
		elif _circles == 0:
			_circles = way
			rider.combo.add("Circle", 60)
		_circle = 0.0
	_go_around_lake()


## All the way round, along the trail with the lanterns.
func _go_around_lake() -> void:
	var trail: Array = Land.places.ice.trail
	var p := Vector2(
		(rider.position.x - trail[0]) / trail[2], (rider.position.z - trail[1]) / trail[3]
	)
	if p.length() < 0.62:
		_lap_before = NAN
		_lap = 0.0
		return
	var now := p.angle()
	if not is_nan(_lap_before):
		_lap += wrapf(now - _lap_before, -PI, PI)
	_lap_before = now
	if absf(_lap) > FULL_TURN:
		_lap = 0.0
		rider.combo.add("Round the Lake", 900)
		Sfx.play("flag")


func _is_new(thing: Variant, now: int, rest: int) -> bool:
	if now < int(_passed.get(thing, 0)):
		return false
	_passed[thing] = now + rest
	return true
