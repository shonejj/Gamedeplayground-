extends Node
## Takes a picture of every area: godot --path game res://tests/shots.tscn -- <output folder>

const SPOTS := {
	"camp": Vector3(1.6, 0.1, 2.6),
	"field": Vector3(0.6, 0.1, -23.5),
	"ramparts": Vector3(17.4, 0.9, 0),
	"throne": Vector3(39.0, 5.7, 1.4),
}


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	Game.save_path = "user://shots.json"
	Game.delete_save()
	var main: Node = load("res://main/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	for spot: String in SPOTS:
		Game.player.global_position = SPOTS[spot]
		Game.player.velocity = Vector3.ZERO
		if spot == "field":
			_build_defence()
		await get_tree().create_timer(6.6 if spot == "field" else 0.75).timeout
		if spot != "camp":
			_press("attack")
		await get_tree().create_timer(0.12).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, spot])
	get_tree().quit()


func _build_defence() -> void:
	Game.give("scrap", 30)
	for pad: Node in get_tree().get_nodes_in_group("interactables"):
		if pad.name in ["Pad1", "Pad3"]:
			pad.call("interact", Game.player)
	get_tree().root.find_child("Defence", true, false).call("start")


func _press(action: String) -> void:
	Input.action_press(action)
	await get_tree().create_timer(0.05).timeout
	Input.action_release(action)
