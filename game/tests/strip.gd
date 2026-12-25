extends "res://tests/tour.gd"
## Eight moments of a movement in a row, to judge how a body moves. Runs like tour.gd:
## scenes are functions named _something. Make your own file that extends this one for more.


## Films what is going on now from aside. turn: how far around the player the camera stands, 0 is
## behind. far, high: metres. step: seconds between two pictures.
func _eight(what: String, turn := 2.3, far := 4.4, high := 1.3, step := 0.1) -> void:
	var view := get_viewport()
	view.disable_3d = false
	_game.camera.set_process(false)
	for i in 8:
		await _wait(step)
		var middle := _rider.visible_position + Vector3.UP * 1.0
		var from := Basis(Vector3.UP, _rider.visible_heading + turn) * Vector3(0.0, high, far)
		_game.camera.position = middle + from
		_game.camera.look_at(middle)
		for k in 2:
			await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var wide := image.get_height() * 3 / 4
		image = image.get_region(
			Rect2i((image.get_width() - wide) / 2, 0, wide, image.get_height())
		)
		image.save_png(_folder.path_join("%s_%d.png" % [what, i]))
	_game.camera.set_process(true)
	view.disable_3d = true


func _skate_fast() -> void:
	_start_skating(26.0, 9.0, Vector2(-1, 0), 6.0)
	Input.action_press("move_up")
	Input.action_press("tuck")
	await _wait(1.2)
	await _eight("skate_fast")
