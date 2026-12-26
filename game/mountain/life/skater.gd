class_name Skater
extends Skier
## Somebody on skates, going round and round. Some of them stop now and then to spin on one foot.

const ON_ICE: Array[String] = ["skate", "hail", "sway", "slip", "get_up"]
const TWIRL := 9.0  # radians per second at most
const TWIRL_TIME := 3.2

var loop: Loop
var beat := 0.5  # strides per second
var side := 0.0  # metres to the side they swing
var rests := INF  # seconds between two pirouettes

var _twirl := 0.0  # seconds left
var _spun := 0.0
var _wait := 0.0


func _init() -> void:
	moves = ON_ICE


func pose() -> Color:
	if five == null and _twirl > 0.0 and act == Act.SKI:
		return People.moment("twirl", 0.0, style)
	return super()


func pass_by(delta: float, land: Land) -> void:
	_twirl = 0.0
	super(delta, land)


func move(delta: float, land: Land, rider: Rider) -> void:
	super(delta, land, rider)
	_wait += delta
	if _twirl <= 0.0 and _wait > rests and act == Act.SKI:
		_twirl = TWIRL_TIME
		_wait = 0.0
	if _twirl > 0.0:
		_twirl -= delta
		var gone := 1.0 - _twirl / TWIRL_TIME
		_spun += TWIRL * sin(clampf(gone, 0.0, 1.0) * PI) * delta
		if _twirl <= 0.0 or act != Act.SKI:
			_twirl = 0.0
			_spun = 0.0
		place.basis = Basis(Vector3.UP, _spun) * place.basis
	elif is_up():
		# Lean into the curve.
		var turning := _turn.x.dot(loop.at(along + 3.0)[1]) * pace * pace / 3.0
		place.basis = place.basis * Basis(Vector3.BACK, -clampf(turning / GRAVITY, -0.35, 0.35))


func _go(delta: float) -> void:
	along = fposmod(along + pace * _quick * delta, loop.length)


func _path() -> Array[Vector3]:
	var found := loop.at(along)
	var right := found[1].cross(Vector3.UP)
	# A whole number of waves fits into a round, so nobody jumps aside where the line closes.
	var waves := maxf(roundf(loop.length * 0.11 / TAU), 1.0) * TAU / loop.length
	found[0] += right * (_aside + sin(along * waves + phase) * side)
	return found


func _wanted_pace(rider: Rider) -> float:
	return 0.0 if _twirl > 0.0 else super(rider)


func rhythm() -> float:
	return clock * beat + phase
