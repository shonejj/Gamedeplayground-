class_name Sledger
extends Skier
## Somebody going down on a wooden sledge, in lazy curves. Nobody falls off: a hard knock sends it
## spinning round, with both arms in the air.

const ON_SLEDGE: Array[String] = [
	"sledge_ride", "sledge_cheer", "sledge_spin", "sledge_spin", "sledge_ride"
]
const SPIN := 1.1  # seconds for a whole turn

var _spins := 0.0  # seconds left


func _init() -> void:
	moves = ON_SLEDGE


func pass_by(delta: float, land: Land) -> void:
	_spins = 0.0
	super(delta, land)


func move(delta: float, land: Land, rider: Rider) -> void:
	super(delta, land, rider)
	if _spins > 0.0:
		_spins = maxf(_spins - delta, 0.0)
		place.basis = place.basis.rotated(
			place.basis.y.normalized(), smoothstep(0.0, 1.0, _spins / SPIN) * TAU
		)


func hit(out: Vector3, hard: float) -> bool:
	super(out, minf(hard, HARD))
	if hard > HARD * 0.6 and _spins == 0.0:
		_spins = SPIN
		_quick = 0.35
	return false
