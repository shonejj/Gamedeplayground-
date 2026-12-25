class_name Keys
## Which device the player is using, and what the key or button for an action is called there.

enum Device { KEYBOARD, PAD, TOUCH }
## Whose pad it is: the same place has another name on each of them.
enum Brand { XBOX, PLAYSTATION, NINTENDO }

const PUSHED := 0.5  # a stick that is out so far is meant; less may just be an old one
const PAD: Array[Dictionary] = [
	{
		"jump": "A",
		"tuck": "B",
		"trick": "X",
		"interact": "Y",
		"map": "View",
		"pause": "Menu",
		"camera_left": "LB",
		"camera_right": "RB",
	},
	{
		"jump": "cross",
		"tuck": "circle",
		"trick": "square",
		"interact": "triangle",
		"map": "Share",
		"pause": "Options",
		"camera_left": "L1",
		"camera_right": "R1",
	},
	{
		"jump": "B",
		"tuck": "A",
		"trick": "Y",
		"interact": "X",
		"map": "minus",
		"pause": "plus",
		"camera_left": "L",
		"camera_right": "R",
	},
]
## Long names of keys that are too long for a small picture of one.
const SHORT := {
	"Escape": "Esc",
	"Control": "Ctrl",
	"Kp Enter": "Enter",
	"Left": "left",
	"Right": "right",
	"Up": "up",
	"Down": "down"
}

static var device := Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD
static var brand := Brand.XBOX
static var pad := 0  # the number of the pad in use
static var _names := {}


static func notice(event: InputEvent) -> void:
	if event is InputEventKey or _is_mouse(event):
		device = Device.KEYBOARD
	elif (
		event is InputEventJoypadButton
		or event is InputEventJoypadMotion and absf(event.axis_value) > PUSHED
	):
		if device != Device.PAD or pad != event.device:
			pad = event.device
			brand = brand_of(Input.get_joy_name(pad))
		device = Device.PAD
	elif event is InputEventScreenTouch:
		device = Device.TOUCH


## A real mouse, not a finger that is passed on as one.
static func _is_mouse(event: InputEvent) -> bool:
	if event is not InputEventMouse or event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	var moved := event as InputEventMouseMotion
	return moved == null or moved.relative.length() > 2.0


static func brand_of(pad_name: String) -> Brand:
	var text := pad_name.to_lower()
	for word: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if word in text:
			return Brand.NINTENDO
	for word: String in ["ps3", "ps4", "ps5", "dualsense", "dualshock", "sony", "playstation"]:
		if word in text:
			return Brand.PLAYSTATION
	# This is what a PlayStation 4 pad calls itself, and nothing else.
	return Brand.PLAYSTATION if text == "wireless controller" else Brand.XBOX


## The name of the key or button, "" on a touch screen.
static func of(action: String, on := device) -> String:
	match on:
		Device.TOUCH:
			return ""
		Device.PAD:
			return PAD[brand].get(action, "")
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
			var text := OS.get_keycode_string(code)
			return SHORT.get(text, text)
	return ""


## A short push in the hands, if the pad can do it and the player likes it.
static func rumble(strength: float, seconds: float) -> void:
	if device == Device.PAD and Journey.settings.get("rumble", true):
		Input.start_joy_vibration(pad, strength * 0.6, strength, seconds)
