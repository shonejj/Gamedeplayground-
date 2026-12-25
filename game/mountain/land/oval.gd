class_name Oval
extends RefCounted
## A field of swept ice with round corners, and a low bank of snow around it.

const BANK := 0.42  # height of the snow at its edge
const WIDE := 0.85  # from the middle of the bank to its foot
const GAP := 3.2  # half the width of a way in

var middle: Vector3
var half: Vector2
var corner: float
var length: float
## Where the bank is open.
var gaps := PackedVector3Array()


func _init(shape: Array, height: float) -> void:
	middle = Vector3(shape[0], height, shape[1])
	half = Vector2(shape[2], shape[3])
	corner = shape[4]
	length = 4.0 * (half.x + half.y - 2.0 * corner) + TAU * corner


## Metres outside the edge, negative on the ice.
func outside(at: Vector3) -> float:
	var q := Vector2(absf(at.x - middle.x), absf(at.z - middle.z)) - half + Vector2.ONE * corner
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - corner


## The shortest way out, flat.
func out(at: Vector3) -> Vector3:
	var p := Vector2(at.x - middle.x, at.z - middle.z)
	var q := p.abs() - half + Vector2.ONE * corner
	var way := Vector2(1.0, 0.0) if q.x > q.y else Vector2(0.0, 1.0)
	if q.x > 0.0 and q.y > 0.0:
		way = q.normalized()
	return Vector3(way.x * signf(p.x), 0.0, way.y * signf(p.y))


## A place so many metres along the edge, looking along it. inside: how far from the edge.
## It begins in the middle of the side towards +x and turns towards +z.
func along(metres: float, inside := 0.0) -> Transform3D:
	var straight := half - Vector2.ONE * corner
	var bend := corner * PI / 2.0
	var left := fposmod(metres, length)
	var at := Vector2(half.x - inside, 0.0)
	var way := Vector2(0.0, 1.0)
	var parts: Array[float] = [straight.y, bend, straight.x * 2.0, bend, straight.y * 2.0]
	parts.append_array([bend, straight.x * 2.0, bend, straight.y])
	for i in parts.size():
		var here := minf(left, parts[i])
		if i % 2 == 0:
			at += way * here
		else:
			var hub := at + Vector2(-way.y, way.x) * (corner - inside)
			at = hub + (at - hub).rotated(here / corner)
			way = way.rotated(here / corner)
		left -= here
		if left <= 0.0:
			break
	var spot := Vector3(middle.x + at.x, middle.y, middle.z + at.y)
	return Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y)), spot)


## Opens the bank at these places along the edge.
func open_at(metres: Array[float]) -> void:
	for gap in metres:
		gaps.append(along(gap).origin)


func is_open(at: Vector3) -> bool:
	for gap in gaps:
		if Vector2(at.x - gap.x, at.z - gap.z).length_squared() < GAP * GAP:
			return true
	return false


## How high the snow of the bank lies here.
func bank_at(at: Vector3) -> float:
	var away := absf(outside(at))
	if away >= WIDE or is_open(at):
		return 0.0
	return BANK * (0.5 + 0.5 * cos(away / WIDE * PI))
