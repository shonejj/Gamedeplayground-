class_name GearScreen
extends CanvasLayer
## The choice of things to ride on over the whole picture, with one button to go on. Opens from the
## menu and at the racks in front of stations and huts. Time stands still meanwhile.

signal picked
signal closed

const NEAR := 3.6  # metres to a rack

var picker := GearPicker.new()

var _done := Button.new()
var _was_paused := false


func _init() -> void:
	layer = 6
	visible = false
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.10, 0.17, 0.30, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	middle.add_child(all)
	all.add_child(picker)
	_done.text = "Done"
	_done.custom_minimum_size = Vector2(300.0, 82.0)
	_done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_done.pressed.connect(close)
	all.add_child(_done)
	picker.picked.connect(picked.emit)


## Whether somebody stands on foot in front of a ski rack.
func is_at_rack(rider: Rider) -> bool:
	if rider.state != Rider.State.WALK:
		return false
	for rack in rider.land.racks:
		if rack.origin.distance_squared_to(rider.position) < NEAR * NEAR:
			return true
	return false


func open() -> void:
	if visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	picker.refresh()
	if Keys.device != Keys.Device.TOUCH:
		picker.focus_here()


func close() -> void:
	if not visible:
		return
	Sfx.play("tap")
	visible = false
	get_tree().paused = _was_paused
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()
