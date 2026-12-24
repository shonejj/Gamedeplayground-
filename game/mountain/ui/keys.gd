class_name Keys
## The name of the key or button for an action, for the device the player is using.

enum Device { KEYBOARD, PAD, TOUCH }

const PAD := {
	"jump": "A", "trick": "X", "tuck": "B", "interact": "Y", "map": "Back", "pause": "Start"
}

static var _names := {}
static var device := Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD


static func notice(event: InputEvent) -> void:
	if (
		event is InputEventKey
		or event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION
	):
		device = Device.KEYBOARD
	elif (
		event is InputEventJoypadButton
		or event is InputEventJoypadMotion and absf(event.axis_value) > 0.5
	):
		device = Device.PAD
	elif event is InputEventScreenTouch:
		device = Device.TOUCH


static func of(action: String) -> String:
	match device:
		Device.TOUCH:
			return ""
		Device.PAD:
			return PAD.get(action, "")
	if action not in _names:
		_names[action] = _key_name(action)
	return _names[action]


## What is printed on the key, whatever the keyboard layout.
static func _key_name(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.physical_keycode
			if OS.has_feature("pc") and DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
	return ""


## "Jump" with its key in front: "Space  Jump".
static func label(action: String, text: String) -> String:
	var key := of(action)
	return text if key == "" else "%s   %s" % [key, text]
