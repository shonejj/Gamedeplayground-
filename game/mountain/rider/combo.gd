class_name Combo
extends RefCounted
## Chains moves together. Every different move in a row raises the multiplier.

signal changed
signal banked(points: int, chain: int)

const HOLD := 3.2  # seconds to start the next move

var chain := 0
var points := 0
var latest := ""
var _moves := {}
var _time_left := 0.0


## name: shown to the player. worth: points before the multiplier.
func add(name: String, worth: int) -> void:
	_moves[name] = int(_moves.get(name, 0)) + 1
	# The same move again counts for less each time, so mixing moves pays.
	points += int(worth / float(_moves[name]))
	chain = mini(chain + 1, 99)
	latest = name
	_time_left = HOLD
	changed.emit()


## Keep the chain alive while something is still going on.
func hold() -> void:
	if chain > 0:
		_time_left = HOLD


func step(delta: float) -> void:
	if chain == 0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		finish()


func finish() -> void:
	if chain == 0:
		return
	var total := points * chain
	var length := chain
	drop()
	banked.emit(total, length)


func drop() -> void:
	chain = 0
	points = 0
	latest = ""
	_moves.clear()
	changed.emit()


## 1 when a move has just been made, 0 when the chain ends.
func freshness() -> float:
	return clampf(_time_left / HOLD, 0.0, 1.0)
