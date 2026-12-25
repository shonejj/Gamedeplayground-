class_name Loop
extends RefCounted
## A closed line to skate along, round after round.

const STEP := 1.5  # metres between its points, roughly

var length := 0.0
var _points := PackedVector2Array()
var _step := STEP


## corners: many points close together, one after the other.
func _init(corners: PackedVector2Array) -> void:
	var whole := 0.0
	for i in corners.size():
		whole += corners[i].distance_to(corners[(i + 1) % corners.size()])
	var count := maxi(int(whole / STEP), 3)
	_step = whole / count
	length = whole
	var gone := 0.0
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var here := a.distance_to(b)
		while _points.size() < count and _points.size() * _step <= gone + here:
			_points.append(a.lerp(b, (_points.size() * _step - gone) / maxf(here, 0.001)))
		gone += here


## The edge of a field, so many metres inside of it.
static func inside(oval: Oval, by: float) -> Loop:
	var corners := PackedVector2Array()
	for i in int(oval.length):
		var at := oval.along(i, by).origin
		corners.append(Vector2(at.x, at.z))
	return Loop.new(corners)


static func ellipse(middle: Vector2, half: Vector2) -> Loop:
	var corners := PackedVector2Array()
	for i in 180:
		corners.append(middle + Vector2.from_angle(i * TAU / 180.0) * half)
	return Loop.new(corners)


## The place so far along, and the direction there.
func at(along: float) -> Array[Vector3]:
	var count := _points.size()
	var k := fposmod(along, length) / _step
	var i := int(k) % count
	var t := k - int(k)
	var a := _points[(i + count - 1) % count]
	var b := _points[i]
	var c := _points[(i + 1) % count]
	var d := _points[(i + 2) % count]
	var spot := b.cubic_interpolate(c, a, d, t)
	var way := (c - a).lerp(d - b, t).normalized()
	return [Vector3(spot.x, 0.0, spot.y), Vector3(way.x, 0.0, way.y)]
