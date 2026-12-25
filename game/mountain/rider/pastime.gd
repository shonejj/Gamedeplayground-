class_name Pastime
extends RefCounted
## What the player does for no other reason than that it is nice: sitting in the snow or on a bench,
## lying in a deck chair, taking a hot chocolate, ringing the bell on the summit. This part knows
## what goes on and for how long; how the body moves is in PastimePoses. Any push on the stick ends
## it at once.

signal began
signal ended

enum Kind { SNOW, BENCH, TABLE, CHAIR, TAKE, BELL }

const DROWSY := 14.0  # seconds somebody sits in the snow before lying back
## Seconds it takes to get up again, for each kind.
const GET_UP: Array[float] = [0.42, 0.38, 0.38, 0.50, 0.20, 0.25]
const FROM_LYING := 0.72
## Those that are over by themselves after so many seconds.
const LASTS := {Kind.TAKE: 1.3, Kind.BELL: 7.0}
const WALK := 2.8  # metres per second, on the way to a seat
const SWEEP := 1.5  # seconds for the arms of a snow angel to go up and down once

var kind := Kind.SNOW
var time := 0.0  # seconds since it began
var leaving := -1.0  # seconds since getting up began; below zero as long as it goes on
var lying := -1.0  # seconds since lying back in the snow; below zero while sitting
var sweeping := -1.0  # seconds since beginning a snow angel
## Where the body belongs, facing -z. On a bench this is where the feet stand.
var place := Transform3D.IDENTITY
var has_mug := false

var _up := Vector3.UP  # in the snow you lie along the slope
var _out := Vector3.ZERO  # where to stand afterwards
var _waits := 0.0


## Walk along this way and begin at its end. where: the seat.
func begin(rider: Rider, what: Kind, where: Transform3D, path: Array[Vector3]) -> void:
	kind = what
	place = where
	_out = path[-1]
	_up = Vector3.UP
	if what == Kind.SNOW:
		_up = rider.land.normal_at(where.origin.x, where.origin.z, 1.2)
	_waits = 0.0
	rider.stroll(path)


func facing() -> float:
	return place.basis.get_euler().y


## The way is behind you. Whether you also face the right way by now.
func is_ready(rider: Rider, delta: float) -> bool:
	_waits += delta
	return absf(wrapf(rider.heading - facing(), -PI, PI)) < 0.5 or _waits > 0.8


func start() -> void:
	time = 0.0
	leaving = -1.0
	lying = -1.0
	sweeping = -1.0
	began.emit()


## One movement step. pushes: the player wants to go. Returns whether it is over.
func step(rider: Rider, pushes: bool, delta: float) -> bool:
	time += delta
	var stays := leaving < 0.0
	rider.velocity = Vector3.ZERO
	rider.position = rider.position.lerp(place.origin if stays else _out, 1.0 - exp(-8.0 * delta))
	rider.heading = lerp_angle(rider.heading, facing(), 1.0 - exp(-7.0 * delta))
	rider.up = rider.up.lerp(_up if stays else Vector3.UP, 1.0 - exp(-6.0 * delta)).normalized()
	if not stays:
		leaving += delta
		if leaving < way_up():
			return false
		ended.emit()
		return true
	if lying >= 0.0:
		lying += delta
	elif time > DROWSY:
		lie_back()
	if sweeping >= 0.0:
		sweeping += delta
	if pushes or time > float(LASTS.get(kind, INF)):
		leaving = 0.0
	return false


## Whether the hands are on the rope of the bell.
func pull_time() -> bool:
	return kind == Kind.BELL and leaving < 0.0 and time > 0.7 and time < float(LASTS[Kind.BELL])


func is_rest() -> bool:
	return kind != Kind.TAKE and kind != Kind.BELL


func lie_back() -> void:
	if kind == Kind.SNOW and lying < 0.0:
		lying = 0.0


func can_make_angel() -> bool:
	return kind == Kind.SNOW and lying > 2.2 and sweeping < 0.0 and leaving < 0.0


func make_angel() -> void:
	sweeping = 0.0


## 0 with arms and legs closed, 1 wide open.
func angel_open() -> float:
	return 0.5 - 0.5 * cos(minf(sweeping / SWEEP, 3.5) * TAU) if sweeping > 0.0 else 0.0


## How long it takes to get back on the feet.
func way_up() -> float:
	return FROM_LYING if lying > 0.8 else GET_UP[kind]
