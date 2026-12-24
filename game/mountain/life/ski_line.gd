class_name SkiLine
## The middle of a run as a smooth line, for people to swing around.
##
## The run comes as points 12 m apart, with hairpins between them. One careful skier follows it
## first; the others swing around that path, less so in tight bends. That way everyone's tracks are
## ones a pair of skis can really cut.

const STEP := 4.0
const FROM := 12.0  # metres between the points of a run
const AHEAD := 24.0  # how far down the run people look
const ROUND := 12.0  # the smallest circle the line itself turns, in metres
const TIGHT := 0.45  # how much of a bend's radius people use up at most

var length := 0.0
var _points: PackedVector2Array = []
var _sides: PackedVector2Array = []
var _room: PackedFloat32Array = []


func _init(run: PackedVector3Array) -> void:
	_follow(run)
	var count := _points.size()
	for i in count:
		var way := _points[mini(i + 1, count - 1)] - _points[maxi(i - 1, 0)]
		_sides.append(Vector2(-way.y, way.x).normalized())
	for i in count:
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, count - 1)
		var bend := (
			absf(_sides[a].angle_to(_sides[b])) / maxf(_points[a].distance_to(_points[b]), 0.1)
		)
		_room.append(TIGHT / maxf(bend, 0.01))
	# Make room early before a bend, and only slowly after it.
	for i in range(1, count):
		_room[i] = minf(_room[i], _room[i - 1] + 0.12 * STEP)
	for i in range(count - 2, -1, -1):
		_room[i] = minf(_room[i], _room[i + 1] + 0.12 * STEP)
	length = (count - 1) * STEP


## Someone skis down the run, looking a little ahead and never turning too tightly.
func _follow(run: PackedVector3Array) -> void:
	var here := Vector2(run[0].x, run[0].z)
	var way := (Vector2(run[1].x, run[1].z) - here).normalized()
	var goal := 0.0  # the point they head for, counted in points of the run
	var last := run.size() - 1.0
	_points.append(here)
	for i in int(last * FROM / STEP * 1.5):
		var aim := here
		while goal < last and here.distance_to(aim) < AHEAD:
			goal = minf(goal + 0.1, last)
			var p := run[int(goal)].lerp(run[mini(int(goal) + 1, run.size() - 1)], fmod(goal, 1.0))
			aim = Vector2(p.x, p.z)
		if goal >= last:
			return
		way = way.rotated(clampf(way.angle_to(aim - here), -STEP / ROUND, STEP / ROUND))
		here += way * STEP
		_points.append(here)


## The place and the direction of someone who swings around the line.
## sway: how far to each side. swing: the angle of the swing. pace: its change for every metre.
func at(along: float, sway: float, swing: float, pace: float) -> Array[Vector3]:
	var k := clampf(along / STEP, 0.0, _points.size() - 1.001)
	var i := int(k)
	var side := _sides[i].lerp(_sides[i + 1], k - i).normalized()
	var reach := minf(sway, lerpf(_room[i], _room[i + 1], k - i))
	var spot := _points[i].lerp(_points[i + 1], k - i) + side * sin(swing) * reach
	var way := (Vector2(side.y, -side.x) + side * cos(swing) * reach * pace).normalized()
	return [Vector3(spot.x, 0.0, spot.y), Vector3(way.x, 0.0, way.y)]
