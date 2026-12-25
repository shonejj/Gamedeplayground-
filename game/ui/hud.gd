extends CanvasLayer
## Bars, item counts, prompts, messages, story text, pause menu and touch controls.

var _lines: PackedStringArray
var _toast_tween: Tween
var _title_tween: Tween

@onready var _health: ProgressBar = %Health
@onready var _stamina: ProgressBar = %Stamina
@onready var _hunger: ProgressBar = %Hunger
@onready var _items: Label = %Items
@onready var _prompt: Label = %Prompt
@onready var _toast: Label = %Toast
@onready var _title: Label = %AreaTitle
@onready var _dialogue: PanelContainer = %Dialogue
@onready var _speaker: Label = %Speaker
@onready var _line: Label = %Line
@onready var _pause: Control = %Pause
@onready var _touch: Control = %Touch


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for child in get_children():
		if child is Control:
			(child as Control).theme = preload("res://ui/theme.tres")
	var player := Player.now
	player.health_changed.connect(_set_bar.bind(_health))
	player.stamina_changed.connect(_set_bar.bind(_stamina))
	player.hunger_changed.connect(_set_bar.bind(_hunger))
	player.prompt_changed.connect(_show_prompt)
	Game.changed.connect(_show_items)
	Game.toast.connect(_show_toast)
	Game.talk.connect(_start_talk)
	CameraRig.now.zone_changed.connect(_show_area)
	%Resume.pressed.connect(_set_paused.bind(false))
	%StartOver.pressed.connect(_start_over)
	# "godot --path game -- --touch" shows the touch controls on a computer.
	var forced := "--touch" in OS.get_cmdline_user_args()
	_touch.visible = forced or DisplayServer.is_touchscreen_available()
	_set_bar(player.health, player.max_health, _health)
	_show_items()
	if CameraRig.now.zone:
		_show_area(CameraRig.now.zone)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_set_paused(not get_tree().paused)
	elif Game.talking and not get_tree().paused:
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
			_next_line()


func _set_bar(value: float, max_value: float, bar: ProgressBar) -> void:
	bar.max_value = max_value
	bar.value = value


func _show_items() -> void:
	_items.text = "Scrap %d   Berries %d" % [Game.count("scrap"), Game.count("berry")]


func _show_prompt(text: String) -> void:
	_prompt.visible = text != ""
	_prompt.text = text if _touch.visible else "[E] " + text


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast_tween = _fade(_toast, _toast_tween, 2.2)


func _show_area(zone: CameraZone) -> void:
	if zone.title == "" or zone.title == _title.text:
		return
	_title.text = zone.title
	_title_tween = _fade(_title, _title_tween, 1.8)


func _fade(label: Label, old: Tween, hold: float) -> Tween:
	if old:
		old.kill()
	label.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.25)
	tween.tween_interval(hold)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	return tween


func _start_talk(speaker: String, lines: PackedStringArray) -> void:
	_speaker.text = speaker
	_lines = lines
	Game.talking = true
	_dialogue.visible = true
	_line.text = _lines[0]


func _next_line() -> void:
	_lines.remove_at(0)
	if _lines.is_empty():
		_dialogue.visible = false
		# Wait a frame so the same button press does not start talking again.
		await get_tree().process_frame
		await get_tree().physics_frame
		Game.talking = false
	else:
		_line.text = _lines[0]


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause.visible = paused
	if paused:
		%Resume.grab_focus()


func _start_over() -> void:
	_set_paused(false)
	Game.new_game()
	Game.delete_save()
	get_tree().reload_current_scene()
