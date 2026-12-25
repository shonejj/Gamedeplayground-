class_name Loading
extends CanvasLayer
## The first scene. It is tiny, so there is something to see at once, and it brings the mountain in
## while a bar shows how far that is. The picture stays until the whole game has been drawn once.
##
## In a browser the page around the game (web/page.html) shows the same picture, already during the
## download.

const GAME := "res://mountain/mountain.tscn"
const FOLDERS: Array[String] = ["res://mountain/world/", "res://mountain/sound/"]
const FILES_UNTIL := 0.45  # this part of the bar is for files, the rest for drawing everything once
const BREATH := 40  # after so many milliseconds a browser gets time for its own work
const FLAKES := 70

static var now: Loading

var _part := 0.0
var _shown := 0.0
var _held: Array[Resource] = []  # so nothing is thrown away before the game takes it
var _time := 0.0

@onready var _root: Control = $Root
@onready var _bar: ColorRect = $Root/Bar
@onready var _snow: Control = $Root/Snow


func _ready() -> void:
	now = self
	Page.attach(get_tree())
	Page.mark("engine runs")
	visible = not OS.has_feature("web")
	_bar.draw.connect(_draw_bar)
	_snow.draw.connect(_draw_snow)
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
	_shown = 1.0
	_bar.queue_redraw()
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, 0.7)
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += minf(delta, 0.1)
	# The first big files take the longest. The bar moves a little all the same, so nobody worries.
	var creep := 0.3 * (1.0 - exp(-_time / 9.0))
	_shown = lerpf(_shown, maxf(_part, creep), 1.0 - exp(-minf(delta, 0.05) * 6.0))
	_bar.queue_redraw()
	_snow.queue_redraw()


func _draw_bar() -> void:
	var whole := Rect2(Vector2.ZERO, _bar.size)
	_pill(whole, Color(1.0, 1.0, 1.0, 0.33))
	whole.size.x = maxf(whole.size.x * _shown, whole.size.y)
	_pill(whole, Color.WHITE)


func _pill(place: Rect2, color: Color) -> void:
	var r := place.size.y / 2.0
	_bar.draw_circle(place.position + Vector2(r, r), r, color)
	_bar.draw_circle(place.position + Vector2(place.size.x - r, r), r, color)
	_bar.draw_rect(
		Rect2(place.position.x + r, place.position.y, place.size.x - 2.0 * r, 2.0 * r), color
	)


func _draw_snow() -> void:
	var room := _snow.size + Vector2.ONE * 20.0
	for i in FLAKES:
		var near := 0.4 + 0.6 * fposmod(i * 0.618, 1.0)
		var x := i * 137.5 - _time * 14.0 * near + sin(_time * 0.7 + i) * 9.0
		var y := i * 71.3 + _time * 52.0 * near
		var at := Vector2(fposmod(x, room.x), fposmod(y, room.y)) - Vector2.ONE * 10.0
		_snow.draw_circle(at, 2.6 * near, Color(1.0, 1.0, 1.0, 0.75 * near))
