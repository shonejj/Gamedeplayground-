class_name HintLine
extends PanelContainer
## One short lesson at the bottom of the screen: pictures of keys or moving fingers, and a few
## words.

var _row := HBoxContainer.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 11)
	add_child(_row)


## Pairs of a picture and words. The picture is an action, "move", or for fingers "look" or "flick".
func say(parts: Array) -> void:
	for old in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	for part: Array in parts:
		if _row.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 14.0
			_row.add_child(gap)
		var words := Label.new()
		words.text = part[1]
		if Keys.device == Keys.Device.TOUCH or part[0] in ["move", "look", "flick"]:
			if part[0] != "":
				_row.add_child(HandSign.new(part[0]))
		elif part[0] != "":
			_row.add_child(KeyCap.new(part[0]))
		_row.add_child(words)
	reset_size()
