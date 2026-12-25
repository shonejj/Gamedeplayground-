class_name Loading
extends CanvasLayer
## The first scene. It is tiny, so there is something to see at once: the opening picture. Behind
## it the mountain comes in, and it stays until everything in view has been drawn once.
##
## In a browser the page around the game (web/page.html) shows the same, already during the
## download.

const GAME := "res://mountain/mountain.tscn"
const FOLDERS: Array[String] = ["res://mountain/world/", "res://mountain/sound/"]
const FILES_UNTIL := 0.45  # this part of the way is for files, the rest for drawing everything once
const BREATH := 40  # after so many milliseconds a browser gets time for its own work
const FADE := 1.1

static var now: Loading

var _part := 0.0
var _shown := 0.0
var _held: Array[Resource] = []  # so nothing is thrown away before the game takes it
var _time := 0.0
var _opening: Opening


func _ready() -> void:
	now = self
	Page.attach(get_tree())
	Page.mark("engine runs")
	Pictures.begin(get_tree())
	if not OS.has_feature("web"):
		_opening = Opening.new()
		add_child(_opening)
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("threads"):
		await _load_beside()
	else:
		await _load_here()
	Page.mark("files read")
	var game := (_held[-1] as PackedScene).instantiate()
	Page.mark("game made")
	get_tree().root.add_child(game)
	Page.mark("game built")
	get_tree().current_scene = game


## The game calls this while it draws everything for the first time, from 0 to 1.
static func tell(part: float) -> void:
	if now:
		now._tell(FILES_UNTIL + part * (1.0 - FILES_UNTIL))


## The game can be seen now.
static func finish() -> void:
	Page.show_game()
	if now:
		now._leave()
		now = null


func _files() -> PackedStringArray:
	var all := PackedStringArray()
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			if not file.ends_with("/"):
				all.append(folder + file)
	all.append(GAME)
	return all


## Several files at a time, while the picture keeps moving.
func _load_beside() -> void:
	var files := _files()
	for file in files:
		ResourceLoader.load_threaded_request(file)
	var done := 0
	while done < files.size():
		var state := ResourceLoader.load_threaded_get_status(files[done])
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			continue
		_held.append(ResourceLoader.load_threaded_get(files[done]))
		done += 1
		_tell(FILES_UNTIL * done / files.size())


## Without threads, one after the other.
func _load_here() -> void:
	var files := _files()
	var since := Time.get_ticks_msec()
	for file in files:
		_held.append(load(file))
		if Time.get_ticks_msec() - since > BREATH:
			_tell(FILES_UNTIL * _held.size() / files.size())
			await get_tree().process_frame
			since = Time.get_ticks_msec()


func _tell(part: float) -> void:
	_part = maxf(_part, part)
	Page.show_progress(_part)


func _leave() -> void:
	_held.clear()
	if _opening == null:
		queue_free()
		return
	_opening.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_part = 1.0
	var tween := create_tween()
	tween.tween_property(_opening, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	if _opening == null:
		return
	_time += minf(delta, 0.1)
	# The first big files take the longest. It goes on a little all the same, so nobody worries.
	var creep := 0.3 * (1.0 - exp(-_time / 9.0))
	_shown = lerpf(_shown, maxf(_part, creep), 1.0 - exp(-minf(delta, 0.05) * 6.0))
	_opening.part = _shown
