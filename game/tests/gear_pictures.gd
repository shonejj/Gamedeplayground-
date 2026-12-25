extends "res://tests/tour.gd"
## Takes the pictures for the choice of things to ride on (ui/gear_*.png), after a change of a model
## or a pose:
##   godot --path game --rendering-method gl_compatibility --resolution 1280x1280 \
##     res://tests/gear_pictures.tscn -- <folder> pictures

## Leaning (-1 left, 1 right), and from where: around the rider, up, away, and how high to look.
const POSES := {
	"skis": [0.60, 2.75, 0.55, 3.35, 0.98],
	"snowboard": [-0.62, 2.80, 0.55, 3.30, 0.90],
	"surfer": [0.60, 2.45, 0.60, 3.25, 0.92],
	"sledge": [0.50, 2.60, 0.75, 3.00, 0.72],
}


func _pictures() -> void:
	# Level ground, with the sun behind the camera.
	_put(Vector2(-60, 780), Vector2(-60, 900))
	var view := get_viewport()
	view.transparent_bg = true
	_game.hud.visible = false
	_game.get_node("Hud").visible = false
	_game.camera.set_process(false)
	_game.camera.cull_mask = 2
	_game.camera.fov = 34.0
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.72, 0.82, 1.0)
	air.ambient_light_energy = 0.9
	_game.camera.environment = air
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	for other: String in ["Land", "Scenery", "Forest", "Weather", "Crowd", "SoftEdges"]:
		_game.get_node(other).visible = false
	_rider.set_physics_process(false)
	var sun := Land.vec(Land.places.to_sun)
	for gear in Gear.all():
		for look in maxi(gear.looks.size(), 1):
			Journey.settings.gear = gear.id
			Journey.settings.gear_look = look
			_game.apply_settings()
			var how: Array = POSES[gear.id]
			_rider.heading = atan2(sun.x, sun.z) - how[1]
			_rider.cut()
			_rider.state = Rider.State.SKI
			_rider.velocity = _rider.forward() * 14.0
			_rider.bank = how[0]
			_rider.skiing.rests = 0.0
			for part: VisualInstance3D in _game.body.find_children(
				"*", "VisualInstance3D", true, false
			):
				part.layers = 2
			for i in 90:
				await get_tree().process_frame
			var middle := _rider.position + Vector3.UP * how[4]
			var from := Basis(Vector3.UP, _rider.heading + how[1]) * Vector3(0.0, how[2], how[3])
			_game.camera.position = middle + from * 1.55
			_game.camera.look_at(middle)
			view.disable_3d = false
			for i in 3:
				await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			view.disable_3d = true
			var id: String = gear.looks[look] if gear.looks else gear.id
			image.save_png(_folder.path_join("gear_%s.png" % id))
