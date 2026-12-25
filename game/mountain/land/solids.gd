class_name Solids
extends RefCounted
## Walls to bump into: houses, stations, railings, benches. Each one is a box that stands upright
## and may be turned, with an optional roof on top. Found through a grid, so it does not matter how
## many there are: Land.touching() asks here as well.

enum Roof { NONE, GABLE, VAULT }

const SQUARE := 8.0
const REACH := 1.2  # nobody who asks is wider than this
const HEAD := 1.7  # room somebody needs below a thing that hangs in the air

var boxes: Array[Box] = []
var _squares := {}


class Box:
	var id := ""
	var middle: Vector2
	var half: Vector2
	var turn: Vector2  # cosine and sine
	var bottom: float
	var top: float
	var roof := Roof.NONE
	var rise := 0.0  # how much higher the roof is along the middle of the box (its x)

	## A place seen from the box.
	func inside(at: Vector3) -> Vector2:
		var x := at.x - middle.x
		var z := at.z - middle.y
		return Vector2(x * turn.x - z * turn.y, x * turn.y + z * turn.x)

	func outside(p: Vector2) -> Vector2:
		return Vector2(p.x * turn.x + p.y * turn.y, -p.x * turn.y + p.y * turn.x)

	## Height of the roof over a place seen from the box.
	func roof_at(p: Vector2) -> float:
		var out := clampf(absf(p.y) / half.y, 0.0, 1.0)
		return top + rise * (1.0 - out if roof == Roof.GABLE else sqrt(1.0 - out * out))


## place: where the thing stands. from, to: two corners of the box as its model has them.
func add(place: Transform3D, from: Vector3, to: Vector3, id := "") -> Box:
	var box := Box.new()
	var size := place.basis.get_scale()
	var middle := place * ((from + to) * 0.5)
	var ahead := place.basis.x.normalized()
	box.id = id
	box.middle = Vector2(middle.x, middle.z)
	box.half = Vector2(absf(to.x - from.x) * size.x, absf(to.z - from.z) * size.z) * 0.5
	box.turn = Vector2(ahead.x, -ahead.z)
	box.bottom = place.origin.y + minf(from.y, to.y) * size.y
	box.top = place.origin.y + maxf(from.y, to.y) * size.y
	var i := boxes.size()
	boxes.append(box)
	var corner := (
		Vector2(
			absf(box.half.x * box.turn.x) + absf(box.half.y * box.turn.y),
			absf(box.half.x * box.turn.y) + absf(box.half.y * box.turn.x)
		)
		+ Vector2.ONE * REACH
	)
	var a := ((box.middle - corner) / SQUARE).floor()
	var b := ((box.middle + corner) / SQUARE).floor()
	for z in range(int(a.y), int(b.y) + 1):
		for x in range(int(a.x), int(b.x) + 1):
			var key := Vector2i(x, z)
			var list: PackedInt32Array = _squares.get(key, PackedInt32Array())
			list.append(i)
			_squares[key] = list
	return box


## The deepest wall within a circle, in the way Land.touching() tells it: a point to move away from,
## and how far. best: what was found so far.
func touching(at: Vector3, radius: float, best: Vector4) -> Vector4:
	var key := Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))
	if key not in _squares:
		return best
	for i: int in _squares[key]:
		var box := boxes[i]
		if at.y > box.top or at.y + HEAD < box.bottom:
			continue
		var p := box.inside(at)
		var over := p.abs() - box.half
		if over.x >= radius or over.y >= radius:
			continue
		var out: Vector2
		var deep: float
		if over.x > 0.0 and over.y > 0.0:
			var far := over.length()
			deep = radius - far
			out = Vector2(signf(p.x) * over.x, signf(p.y) * over.y) / far
		elif over.x > over.y:
			deep = radius - over.x
			out = Vector2(signf(p.x) if p.x != 0.0 else 1.0, 0.0)
		else:
			deep = radius - over.y
			out = Vector2(0.0, signf(p.y) if p.y != 0.0 else 1.0)
		if deep > best.z:
			var from := Vector2(at.x, at.z) - box.outside(out)
			best = Vector4(from.x, from.y, deep, 0.0)
	return best


## Whether a place is inside something. room: metres to keep from it.
func is_free(at: Vector3, room := 0.0) -> bool:
	return touching(at, maxf(room, 0.001), Vector4.ZERO) == Vector4.ZERO


## The roof under a place, or null: which box it belongs to.
func roof_under(at: Vector3) -> Box:
	var key := Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))
	if key not in _squares:
		return null
	for i: int in _squares[key]:
		var box := boxes[i]
		if box.roof == Roof.NONE or at.y < box.top - 0.5:
			continue
		var p := box.inside(at)
		if absf(p.x) < box.half.x and absf(p.y) < box.half.y and at.y < box.roof_at(p) + 0.1:
			return box
	return null


## Keeps somebody in the air on top of a roof and lets them slide down it. Returns whether there is
## a roof. Nobody ends up inside a house that way, and snow slides off roofs too.
func slide_off(who: Rider, delta: float) -> bool:
	var box := roof_under(who.position)
	if box == null:
		return false
	var p := box.inside(who.position)
	who.position.y = box.roof_at(p) + 0.05
	var down := box.outside(Vector2(0.0, signf(p.y) if p.y != 0.0 else 1.0))
	var out := Vector3(down.x, 0.0, down.y)
	var steep := box.rise / box.half.y
	var along := maxf(who.velocity.dot(out), 1.5) + 9.0 * delta
	var across := who.velocity - out * who.velocity.dot(out)
	across.y = 0.0
	who.velocity = out * along + across * exp(-1.5 * delta) + Vector3.DOWN * along * steep
	return true
