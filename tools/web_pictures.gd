extends SceneTree
## Makes smaller copies of the big surface pictures for the browser version: a tiny one that comes with the
## game, so it can start at once, and a half as big one for phones. tools/export.sh runs this, then lets
## Godot import the copies the same way as the originals, and tools/web_split.py puts them in place.
##   godot --headless --path game --script ../tools/web_pictures.gd -- folder

const TINY := 3  # so many times half as big
const LIGHT := 1
## Not worth it below this many dots.
const SMALLEST := 512 * 512
## These say where things are, so phones need them whole.
const WHOLE: Array[String] = ["cover", "far"]
## The dots of these are looked up one by one: another size would put things in the wrong place.
const NEVER: Array[String] = ["path", "path_way"]

var _list := {}


func _init() -> void:
	var target := OS.get_cmdline_user_args()[0]
	_walk("res://mountain/", target)
	var project := FileAccess.open(target + "/project.godot", FileAccess.WRITE)
	project.store_string('config_version=5\n[application]\nconfig/name="pictures"\n')
	project.close()
	var list := FileAccess.open(target + "/list.json", FileAccess.WRITE)
	list.store_string(JSON.stringify(_list, "\t"))
	list.close()
	quit()


func _walk(folder: String, target: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_walk(folder + sub + "/", target)
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".import") and file.get_basename().get_extension() in ["png", "webp"]:
			_shrink(folder + file.get_basename(), target)


func _shrink(path: String, target: String) -> void:
	var rules := ConfigFile.new()
	rules.load(path + ".import")
	var name := path.get_file().get_basename()
	if name in NEVER or not rules.get_value("params", "mipmaps/generate", false):
		return
	var picture := Image.load_from_file(ProjectSettings.globalize_path(path))
	if picture.get_width() * picture.get_height() <= SMALLEST:
		return
	var made := {"import": (rules.get_value("remap", "path") as String).get_file()}
	for level: Array in [["light", LIGHT], ["tiny", TINY]]:
		if level[0] == "light" and name in WHOLE:
			continue
		var small := picture.duplicate() as Image
		for i: int in level[1]:
			small.shrink_x2()
		var file := "%s_%s.png" % [name, level[0]]
		small.save_png(target + "/" + file)
		var copy := ConfigFile.new()
		copy.set_value("remap", "importer", rules.get_value("remap", "importer"))
		copy.set_value("remap", "type", rules.get_value("remap", "type"))
		for key in rules.get_section_keys("params"):
			copy.set_value("params", key, rules.get_value("params", key))
		copy.save(target + "/" + file + ".import")
		made[level[0]] = file
	_list[path] = made
