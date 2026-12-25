extends "res://tests/film.gd"
## Plays short moments of the game without drawing them, so that their sound can be recorded and
## measured. tools/listen.sh runs it.

const FPS := 30.0
const MOMENTS: Array[String] = [
	"stand",
	"walk",
	"run",
	"cruise",
	"fast",
	"powder",
	"drift",
	"leap",
	"wing",
	"glide",
	"dive",
	"cabin",
	"village",
	"forest",
	"gates"
]  # gdformat: skip


func _ready() -> void:
	Journey.save_path = "user://listen_%d.json" % OS.get_process_id()
	get_viewport().disable_3d = true
	_game = (load("res://mountain/mountain.tscn") as PackedScene).instantiate()
	add_child(_game)
	_rider = _game.rider
	_game.get_node("Quality").set_process(false)
	Journey.settings.music = false
	_game.apply_settings()
	_quick_start()
	for moment in MOMENTS:
		await call("_hear_" + moment)
		_release()
	DirAccess.remove_absolute(Journey.save_path)
	get_tree().quit()


## From here on this moment is measured.
func _listen(moment: String, seconds: float) -> void:
	print("LISTEN %s %.3f %.3f" % [moment, Engine.get_process_frames() / FPS, seconds])


func _hear_stand() -> void:
	_put(_spot("crown", 10.0, 10.0), _spot("crown", 10.0, 40.0))
	await _wait(1.5)
	_listen("stand", 3.0)
	await _wait(3.0)


func _hear_walk() -> void:
	_put(_spot("highdeck", 14.0, 26.0), _spot("highdeck", 0.0, -5.0))
	await _wait(1.0)
	_listen("walk", 2.5)
	for i in 25:
		_steer_to(_spot("highdeck", 0.0, -5.0))
		await _wait(0.1)


func _hear_run() -> void:
	_put(_spot("village", 0.0, -30.0), _spot("village", 0.0, 20.0))
	Input.action_press("tuck")
	_listen("run", 2.5)
	for i in 25:
		_steer_to(_spot("village", 0.0, 30.0))
		await _wait(0.1)


func _hear_cruise() -> void:
	var spot := _on_run("Valley Road", 0.15)
	_put(spot[0], spot[1], 8.0)
	await _ski_along("Valley Road", 1.0, 0.0)
	_listen("cruise", 3.0)
	await _ski_along("Valley Road", 3.0, 0.0)


func _hear_fast() -> void:
	var spot := _on_run("Moonlight", 0.35)
	_put(spot[0], spot[1], 24.0)
	await _ski_along("Moonlight", 0.6, 0.0)
	_listen("fast", 3.0)
	await _ski_along("Moonlight", 3.0, 10.0)


func _hear_powder() -> void:
	_put(_spot("saddle", 155.0, 70.0), _spot("saddle", 55.0, 140.0), 14.0)
	await _wait(0.6)
	_listen("powder", 2.0)
	await _wait(2.0)


func _hear_drift() -> void:
	var spot := _on_run("Long Ribbon", 0.27)
	_put(spot[0], spot[1], 17.0)
	Input.action_press("trick")
	await _ski_along("Long Ribbon", 0.3, 22.0)
	_listen("drift", 2.0)
	await _ski_along("Long Ribbon", 2.0, 22.0)


func _hear_leap() -> void:
	var spot := _on_run("Long Ribbon", 0.27)
	_put(spot[0], spot[1], 15.0)
	await _ski_along("Long Ribbon", 0.8, 0.0)
	_listen("leap", 2.4)
	await _press("jump")
	await _ski_along("Long Ribbon", 2.35, 0.0)


func _hear_wing() -> void:
	_put(_spot("highdeck", 70.0, 45.0), _spot("highdeck", 100.0, 65.0), 15.0, 40.0)
	await _wait(0.4)
	_listen("wing", 2.0)
	await _press("jump")
	await _wait(1.95)


func _hear_glide() -> void:
	await _wait(1.0)
	_listen("glide", 3.0)
	await _wait(3.0)


func _hear_dive() -> void:
	_put(_spot("highdeck", 70.0, 45.0), _spot("highdeck", 100.0, 65.0), 15.0, 140.0)
	await _wait(0.3)
	await _press("jump")
	Input.action_press("tuck")
	await _wait(2.5)
	_listen("dive", 2.5)
	await _wait(2.5)


func _hear_cabin() -> void:
	var lift := _game.lifts[0]
	_rider.place(lift._stop_spots[0] - lift._side * 5.0, 0.0)
	_game.hud.ride_wanted.emit(true)
	for i in 400:
		await _wait(0.05)
		if _rider.state == Rider.State.RIDE:
			break
	await _wait(2.0)
	_listen("cabin", 6.0)
	await _wait(6.0)
	_rider.hop_off()


func _hear_village() -> void:
	_put(_spot("village", 0.0, 0.0), _spot("village", 0.0, 30.0))
	await _wait(1.5)
	_listen("village", 5.0)
	await _wait(5.0)


func _hear_forest() -> void:
	_put(_spot("owl", -12.0, 15.0), _spot("owl", -12.0, 40.0))
	await _wait(3.0)
	_listen("forest", 5.0)
	await _wait(5.0)


func _hear_gates() -> void:
	var gates: Gates = _game.find_children("*", "Gates", true, false)[0]
	var at := gates.spots[0].translated_local(Vector3(0.55, 0.0, 0.0)).origin
	var way := Vector2(gates.spots[0].basis.z.x, gates.spots[0].basis.z.z).normalized()
	_put(Vector2(at.x, at.z) - way * 7.0, Vector2(at.x, at.z) + way * 9.0, 12.0)
	_listen("gates", 1.6)
	await _wait(1.6)
