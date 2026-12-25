class_name Music
extends AudioStreamPlayer
## The music. In a browser the page plays it (web/page.html): the engine would unpack the whole
## piece at once there, into 45 MB of memory.

const PIECE := "res://assets/music/snow.ogg"


func begin() -> void:
	if not OS.has_feature("web"):
		stream = load(PIECE)
		play()


func set_on(on: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameMusic && window.gameMusic(%s)" % str(on), true)
	else:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), not on)
