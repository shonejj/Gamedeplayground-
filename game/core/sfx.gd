extends Node
## Plays the short sounds in assets/sfx: Sfx.play("jump").

const VOICES := 10

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects"
		add_child(voice)
		_players.append(voice)


func play(sound: String, pitch_spread := 0.08) -> void:
	if sound not in _streams:
		_streams[sound] = load("res://assets/sfx/%s.wav" % sound)
	var voice := _players[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _streams[sound]
	voice.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	voice.play()
