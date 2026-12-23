extends Node
## Progress shared by every scene (abilities, items, story flags), plus saving and loading.

signal changed
signal toast(text: String)
signal talk(speaker: String, lines: PackedStringArray)
signal rested

const SAVE_VERSION := 1

## Set by the running level so other systems can find them.
var player: Player
var camera_rig: CameraRig

var talking := false
var save_path := "user://save.json"
var abilities := {}
var items := {}
var flags := {}
var checkpoint := Vector3.INF


func give(item: String, amount := 1) -> void:
	items[item] = count(item) + amount
	changed.emit()


func count(item: String) -> int:
	return items.get(item, 0)


func spend(item: String, amount: int) -> bool:
	if count(item) < amount:
		return false
	give(item, -amount)
	return true


func unlock(ability: String) -> void:
	abilities[ability] = true
	changed.emit()


func has_ability(ability: String) -> bool:
	return abilities.has(ability)


func set_flag(flag: String) -> void:
	flags[flag] = true
	changed.emit()


func has_flag(flag: String) -> bool:
	return flags.has(flag)


func new_game() -> void:
	abilities.clear()
	items.clear()
	flags.clear()
	checkpoint = Vector3.INF
	talking = false
	changed.emit()


func save_game() -> bool:
	var data := {
		"version": SAVE_VERSION,
		"abilities": abilities.keys(),
		"items": items,
		"flags": flags.keys(),
		"checkpoint": [checkpoint.x, checkpoint.y, checkpoint.z],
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


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is not Dictionary or data.get("version", 0) > SAVE_VERSION:
		push_warning("Save file is damaged or from a newer version, starting fresh.")
		return false
	new_game()
	for ability: String in data.get("abilities", []):
		abilities[ability] = true
	for flag: String in data.get("flags", []):
		flags[flag] = true
	for item: String in data.get("items", {}):
		items[item] = int(data["items"][item])
	var at: Array = data.get("checkpoint", [])
	if at.size() == 3:
		checkpoint = Vector3(at[0], at[1], at[2])
	changed.emit()
	return true


func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


## Freeze the action for a moment so hits feel heavy.
func hit_stop(seconds := 0.06) -> void:
	if Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


func shake(amount: float) -> void:
	if camera_rig:
		camera_rig.add_shake(amount)
