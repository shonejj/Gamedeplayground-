extends Node3D
## Eight moments of Stride.pose() from aside, at several speeds: strip strip_figure figure x

const ROWS: Array[Vector2] = [
	Vector2(1.2, 0.0), Vector2(2.0, 0.0), Vector2(5.0, 0.0), Vector2(8.4, 0.0), Vector2(1.8, 0.5)
]


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.9, 0.0)
	add_child(light)
	var camera := Camera3D.new()
	camera.fov = 30.0
	add_child(camera)
	var figure := Figure.new()
	var scene := (load("res://mountain/world/people.glb") as PackedScene).instantiate()
	add_child(scene)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for other in scene.find_children("person_*", "MeshInstance3D", true, false):
		other.visible = false
	figure.wear(skeleton)
	figure.skis = Figure.Skis.HIDDEN
	figure.has_poles = false
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(1.0, 6.0)
	add_child(ground)
	for row in ROWS.size():
		for i in 8:
			Stride.pose(figure, i / 8.0, ROWS[row].x, ROWS[row].y)
			figure.show()
			ground.rotation.x = atan(ROWS[row].y)
			var angle := 1.45 if row % 2 == 0 else 1.45
			camera.position = Basis(Vector3.UP, angle) * Vector3(0.0, 1.0, 4.2)
			camera.look_at(Vector3(0.0, 0.85, 0.0))
			for k in 2:
				await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var wide := image.get_height() * 3 / 4
			image = image.get_region(
				Rect2i((image.get_width() - wide) / 2, 0, wide, image.get_height())
			)
			image.save_png(folder.path_join("%d_%d.png" % [row, i]))
	get_tree().quit()
