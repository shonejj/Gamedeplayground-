class_name GoalMarker
extends Control
## One small pennant that points to the next flag. Nothing else on screen tells you where to go.

@export var rider: Rider

var _spot := Vector2.ZERO
var _way := Vector2.ZERO
var _seen := 0.0


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var flag := Journey.next_flag(rider.position)
	var want := 0.0
	if not flag.is_empty() and camera:
		var at := Land.vec(flag.p) + Vector3.UP * 11.0
		if at.distance_to(rider.position) > 45.0:
			want = 0.85
		var middle := size / 2.0
		var spot := camera.unproject_position(at)
		if camera.is_position_behind(at):
			spot = middle - (spot - middle).normalized() * size.length()
		var room := Rect2(Vector2.ZERO, size).grow_individual(-46, -58, -46, -104)
		_way = Vector2.ZERO
		if not room.has_point(spot):
			_way = (spot - middle).normalized()
			var reach := minf(
				room.size.x / 2.0 / maxf(absf(_way.x), 0.001),
				room.size.y / 2.0 / maxf(absf(_way.y), 0.001)
			)
			spot = room.get_center() + _way * reach
		_spot = _spot.lerp(spot, 1.0 - exp(-12.0 * delta)) if _seen > 0.01 else spot
	_seen = lerpf(_seen, want, 1.0 - exp(-4.0 * delta))
	queue_redraw()


func _draw() -> void:
	if _seen < 0.02:
		return
	draw_circle(_spot, 17.0, Color(0.09, 0.16, 0.29, 0.6 * _seen), true, -1.0, true)
	var white := Color(1, 1, 1, _seen)
	draw_line(_spot + Vector2(-5, 9), _spot + Vector2(-5, -10), white, 2.5, true)
	draw_colored_polygon(
		[_spot + Vector2(-5, -10), _spot + Vector2(10, -5), _spot + Vector2(-5, 1)],
		Color(1.0, 0.45, 0.32, _seen)
	)
	if _way != Vector2.ZERO:
		var tip := _spot + _way * 29.0
		var side := _way.orthogonal() * 6.0
		draw_colored_polygon([tip, tip - _way * 8.0 + side, tip - _way * 8.0 - side], white)
