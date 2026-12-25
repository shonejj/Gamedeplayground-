extends Node
## What the player has done so far, and the save file. Available everywhere as "Journey".

signal flag_reached(id: String)
signal changed

const SAVE_VERSION := 1

var save_path := "user://journey.json"
var flags := {}
## Where to continue: the id of the last flag, or "" for a new game.
var last_flag := ""
var best_combo := 0
var points := 0
## Hints the player has already followed.
var learned := {}
## quality: -1 lets the game choose, 0 to 3 from the best picture to the simplest one.
var settings := {
	"sound": true,
	"music": true,
	"blur": false,
	"rumble": true,
	"quality": -1,
	"wing": 0,
	"gear": "skis",
	"gear_look": 0,
	"goofy": false
}
## How rich a picture this device manages, see quality.gd.
var look := {}
## The flag chosen on the map, or "" for the nearest one not reached yet.
var goal := ""


func reach(id: String) -> bool:
	last_flag = id
	if goal == id:
		goal = ""
	var is_new := id not in flags
	flags[id] = true
	save()
	if is_new:
		flag_reached.emit(id)
	changed.emit()
	return is_new


func bank(amount: int, chain: int) -> void:
	points += amount
	best_combo = maxi(best_combo, chain)
	changed.emit()


func start_over() -> void:
	flags.clear()
	last_flag = ""
	best_combo = 0
	points = 0
	goal = ""
	changed.emit()


func learn(hint: String) -> void:
	if hint not in learned:
		learned[hint] = true
		save()


## The next flag to go for, or an empty dictionary when all are up.
func next_flag(from: Vector3) -> Dictionary:
	var best := {}
	var best_away := INF
	for flag: Dictionary in Land.places.flags:
		if flag.id == goal:
			return flag
		var away := from.distance_to(Land.vec(flag.p))
		if flag.id not in flags and away < best_away:
			best = flag
			best_away = away
	return best


func save() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"flags": flags.keys(),
		"last_flag": last_flag,
		"best_combo": best_combo,
		"points": points,
		"learned": learned.keys(),
		"settings": settings,
		"look": look,
	}
	# Write to a second file first, so a crash can never leave a half-written save.
	var temp := save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("Could not save: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return DirAccess.rename_absolute(temp, save_path) == OK


func load_save() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var reader := JSON.new()
	reader.parse(FileAccess.get_file_as_string(save_path))
	var data: Variant = reader.data
	if data is not Dictionary or int(data.get("version", 0)) != SAVE_VERSION:
		push_warning("Save file is damaged or from another version, starting fresh.")
		return false
	start_over()
	for id: String in data.get("flags", []):
		flags[id] = true
	last_flag = str(data.get("last_flag", ""))
	best_combo = int(data.get("best_combo", 0))
	points = int(data.get("points", 0))
	for hint: String in data.get("learned", []):
		learned[hint] = true
	settings.merge(data.get("settings", {}), true)
	look = data.get("look", {})
	changed.emit()
	return true
