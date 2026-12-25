class_name Repose
extends Node
## While the player rests the game steps back: words and buttons fade away, wind and music soften,
## and the camera goes behind them and drifts out into a wide view. Any movement brings it back.

const VIEW := 47.0
const NEAR := 7.5  # metres behind the player, at first
const WIDE := 21.0  # and after a while
const DRIFT := 38.0  # seconds to get there
const QUIET := -7.0  # decibels
const ANGEL_FROM := 9.0  # metres above a snow angel

@export var rider: Rider
@export var camera: RiderCamera
@export var hud: Hud
@export var touch: TouchControls

## 0 the game as usual, 1 at rest.
var much := 0.0

var _root: CanvasItem
var _marker: CanvasItem
var _time := 0.0
var _side := 1.0
var _above := 0.0
var _lift := Chase.new()
var _music := 0.0  # how loud it usually is


func _ready() -> void:
	_root = hud.get_node("Root")
	_marker = hud.get_node("Root/Marker")
	_music = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))
	camera.guest = _frame
	rider.pastime.began.connect(_on_began)


func _exit_tree() -> void:
	Soundscape.calm = 0.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music"), _music)


func _on_began() -> void:
	if not rider.pastime.is_rest():
		return
	if much <= 0.0:
		_time = 0.0
		_lift.jump(0.0)
	_side = -1.0 if wrapf(camera.yaw - rider.pastime.facing(), -PI, PI) < 0.0 else 1.0
	camera.turn_to(rider.pastime.facing() + 0.35 * _side)


func _process(delta: float) -> void:
	var pastime := rider.pastime
	var rests := rider.state == Rider.State.PASTIME and pastime.is_rest() and pastime.leaving < 0.0
	var before := much
	much = move_toward(much, float(rests), delta / (3.2 if rests else 1.0))
	if much == 0.0 and before == 0.0:
		return
	var t := smoothstep(0.0, 1.0, much)
	_time += delta
	# Once more for a moment, when there is something to do lying down.
	var asks := rests and pastime.can_make_angel() and pastime.lying < 9.0
	_root.modulate.a = move_toward(
		_root.modulate.a, 1.0 if asks else 1.0 - smoothstep(0.1, 0.7, much), delta * 1.8
	)
	_marker.modulate.a = 1.0 - t
	touch.modulate.a = 1.0 - smoothstep(0.1, 0.7, much)
	Soundscape.calm = t
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Music"), _music + QUIET * t)


## The camera has moved as usual. Take it over to where the view is best.
func _frame(delta: float) -> void:
	if much <= 0.0:
		return
	var here := rider.visible_position
	var pastime := rider.pastime
	var out := smoothstep(0.0, 1.0, _time / DRIFT)
	var away := lerpf(NEAR, WIDE, out) * lerpf(1.0, clampf(camera.zoom, 0.6, 1.6), 0.6)
	var yaw := pastime.facing() + (0.42 - 0.20 * out + 0.10 * sin(_time * 0.09)) * _side
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var at := here + back * away + Vector3.UP * (1.7 + away * 0.13)
	# Above the slope behind, and nothing of it between the camera and the player.
	var land := rider.land
	var need := 0.0
	for t: float in [1.0, 0.8, 0.6, 0.4, 0.25]:
		var p := here.lerp(at, t)
		need = maxf(need, (land.floor_at(p + Vector3.UP * 3.0) + 0.5 + 1.2 * t - p.y) / t)
	at.y += _lift.step(need, 0.5, delta)
	# The player sits low in the picture and to one side, the mountains fill the rest.
	var to := here + Vector3.UP * 0.7 - at
	var pitch := asin(to.normalized().y) + deg_to_rad(VIEW) * 0.27
	var aside := atan2(-to.x, -to.z) - 0.17 * _side
	var goal := Transform3D(Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, pitch), at)
	_above = move_toward(_above, float(pastime.sweeping > 0.0), delta / 2.4)
	if _above > 0.0:
		var over := _over_angel(here, pastime.facing())
		goal = goal.interpolate_with(over, smoothstep(0.0, 1.0, _above))
	var t := smoothstep(0.0, 1.0, much)
	camera.transform = camera.transform.interpolate_with(goal, t)
	camera.fov = lerpf(camera.fov, VIEW, t)


## Straight down, slowly turning.
func _over_angel(here: Vector3, facing: float) -> Transform3D:
	var turn := facing + 0.5 * _side + rider.pastime.sweeping * 0.035
	var high := ANGEL_FROM + minf(rider.pastime.sweeping * 0.25, 4.0)
	var tip := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -1.45)
	return Transform3D(tip, here + tip.z * high)
