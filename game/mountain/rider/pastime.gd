class_name Pastime
extends RefCounted
## What the player does for no other reason than that it is nice: sitting in the snow or on a bench,
## petting the dog, ringing a bell. This part knows what goes on and for how long; how the body
## moves is in PastimePoses. Any push on the stick ends it at once.

signal began
signal ended
## Something happens now: a hand reaches the mug, the rope is pulled, a ball of snow is done.
signal moment(what: String)

enum Kind { SNOW, BENCH, TABLE, CHAIR, TAKE, PET, BELL, SCOPE, LANTERN, BUILD }

## So long somebody sits in the snow before lying back.
const DROWSY := 15.0
## Seconds it takes to get up again.
const GET_UP: Array[float] = [0.42, 0.36, 0.36, 0.50, 0.25, 0.40, 0.25, 0.25, 0.25, 0.30]
const FROM_LYING := 0.72
## Those that are over by themselves after so many seconds.
const LASTS := {Kind.TAKE: 1.35, Kind.BELL: 6.2, Kind.LANTERN: 7.5, Kind.BUILD: 6.6}
const WALK := 2.6  # metres per second, on the way to a seat

var kind := Kind.SNOW
var time := 0.0  # seconds since it began
var leaving := -1.0  # seconds since getting up began; below zero as long as it goes on
var lying := -1.0  # seconds since lying back; below zero while sitting
var sweeping := -1.0  # seconds since making a snow angel
## Where the feet stand before sitting down, facing -z.
var place := Transform3D.IDENTITY
## Up from the ground: things in the snow lie along the slope.
var up := Vector3.UP
var thing: Thing
var has_mug := false

var _waits := 0.0  # for the last steps


## Go there and begin. path: the way, without the last step.
func begin(
	rider: Rider, what: Kind, where: Transform3D, of: Thing = null, path: Array[Vector3] = []
) -> void:
	kind = what
	place = where
	thing = of
	up = Vector3.UP
	if what == Kind.SNOW:
		up = rider.land.normal_at(where.origin.x, where.origin.z, 1.2)
	path.append(where.origin)
	rider.stroll(path)
	_waits = 0.0


func facing() -> float:
	return place.basis.get_euler().y


## On foot, turning towards the seat. Returns whether it can begin.
func is_there(rider: Rider, delta: float) -> bool:
	_waits += delta
	return absf(wrapf(rider.heading - facing(), -PI, PI)) < 0.35 or _waits > 0.9


func start() -> void:
	time = 0.0
	leaving = -1.0
	lying = -1.0
	sweeping = -1.0
	began.emit()


func is_going_on(rider: Rider) -> bool:
	return rider.state == Rider.State.PASTIME and leaving < 0.0


## One movement step. pushes: the player wants to go. Returns whether it is over.
func step(rider: Rider, pushes: bool, delta: float) -> bool:
	time += delta
	var quick := 1.0 - exp(-9.0 * delta)
	rider.velocity = Vector3.ZERO
	rider.position = rider.position.lerp(place.origin, quick)
	rider.heading = lerp_angle(rider.heading, facing(), 1.0 - exp(-7.0 * delta))
	rider.up = (
		rider.up.lerp(up if leaving < 0.0 else Vector3.UP, 1.0 - exp(-5.0 * delta)).normalized()
	)
	if leaving >= 0.0:
		leaving += delta
		if leaving >= long_way_up():
			ended.emit()
			return true
		return false
	if lying >= 0.0:
		lying += delta
	elif kind == Kind.SNOW and time > DROWSY:
		lie_back()
	if sweeping >= 0.0:
		sweeping += delta
	if pushes or time > LASTS.get(kind, INF):
		leaving = 0.0
	return false


func lie_back() -> void:
	if kind == Kind.SNOW and lying < 0.0:
		lying = 0.0


func make_angel() -> void:
	if lying > 1.6:
		sweeping = 0.0


func long_way_up() -> float:
	return FROM_LYING if lying > 0.8 else GET_UP[kind]
