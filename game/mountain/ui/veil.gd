class_name Veil
extends CanvasLayer
## Snow light over the whole screen, while the player is brought somewhere else.

var time := 0.35

var _white := ColorRect.new()


func _init() -> void:
	layer = 20


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_white.color = Color("eef4fb")
	_white.modulate.a = 0.0
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_white)


## White at once, until lift().
func cover() -> void:
	_white.modulate.a = 1.0


func lift() -> void:
	_fade(0.0)


## Calls the function while nothing can be seen.
func behind(change: Callable) -> void:
	await _fade(1.0)
	change.call()
	# The new place is drawn for the first time now, which takes longer than a usual picture.
	for i in 3:
		await get_tree().process_frame
	await _fade(0.0)


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(_white, "modulate:a", to, time)
	await tween.finished
