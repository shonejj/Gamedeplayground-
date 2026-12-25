class_name Tricks
extends RefCounted
## What the body does in the air: turns, flips and grabs, and what they are called.
##
## The trick button with the stick to the side turns, up and down flips. The trick button alone is a
## grab, and every new press in the same jump is another one. Pressing "faster" in the air grabs as
## well, so turns and grabs go together; on a snowboard the stick then says where the hand goes.

const ON_ICE := {360: "Toe Loop", 540: "Axel", 720: "Double Loop", 900: "Double Axel"}
const LONG_ENOUGH := 0.2  # seconds to hold on for it to count

## Which grab it is right now, or "".
var grab := ""

var rider: Rider

var _next := 0
var _held := 0.0
var _done: Array[String] = []
var _by_tuck := false
var _was_neutral := false


func _init(of: Rider) -> void:
	rider = of


func begin() -> void:
	grab = ""
	_next = 0
	_held = 0.0
	_done.clear()
	_by_tuck = false
	_was_neutral = false


## How far a turn goes that ends well: a snowboard may land with either end in front.
func whole_turn() -> float:
	return PI if rider.gear.kind == Gear.Kind.BOARD and not rider.on_skates else TAU


## Called in every step in the air. Returns whether a hand holds on to something.
func reach(delta: float, stick: Vector2, trick: bool) -> bool:
	if Input.is_action_just_pressed("tuck"):
		_by_tuck = true
		_choose(stick)
	elif _by_tuck and not Input.is_action_pressed("tuck"):
		_by_tuck = false
		_let_go()
	var is_neutral := trick and maxf(absf(stick.x), absf(stick.y)) <= 0.4
	if is_neutral and not _was_neutral and not _by_tuck:
		_choose(Vector2.ZERO)
	elif not is_neutral and _was_neutral and not _by_tuck:
		_let_go()
	_was_neutral = is_neutral
	if grab == "":
		return false
	_held += delta
	if _held >= LONG_ENOUGH and grab not in _done:
		_done.append(grab)
	return true


func _let_go() -> void:
	grab = ""
	_held = 0.0


func _choose(stick: Vector2) -> void:
	_held = 0.0
	if rider.on_skates:
		grab = "Grab"
		return
	var gear := rider.gear
	if gear.kind == Gear.Kind.BOARD and stick.length() > 0.4:
		var way := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, rider.view_yaw)
		var ahead := way.dot(rider.forward())
		if absf(ahead) > 0.6 * way.length():
			grab = "Nose Grab" if ahead > 0.0 else "Tail Grab"
			return
	grab = gear.grabs[_next % gear.grabs.size()]
	_next += 1


## Landed on the feet: everything done in this jump counts. turns: degrees, in halves.
func count(turns: int, flips: int, backwards: bool, air_time: float) -> void:
	var combo := rider.combo
	if flips > 0:
		var what := "Backflip" if backwards else "Frontflip"
		combo.add(what if flips == 1 else "%d %ss" % [flips, what], 350 * flips)
	if turns >= 360 and rider.on_skates:
		combo.add(ON_ICE.get(turns, "%d Spin" % turns), turns)
	elif turns >= 360 or (turns == 180 and whole_turn() == PI):
		combo.add(_name_turn(turns), turns)
	for one in _done:
		combo.add(one, 160)
	if air_time > 1.1:
		combo.add("Big Air", int(air_time * 130.0))
	begin()


## Turning the chest down the hill first is frontside, the back first is backside.
func _name_turn(turns: int) -> String:
	if rider.gear.kind != Gear.Kind.BOARD:
		return "%d Spin" % turns
	if rider.skiing.is_switch:
		return "Switch %d" % turns
	var is_backside := (rider.spin > 0.0) != rider.is_goofy
	return "%s %d" % ["Backside" if is_backside else "Frontside", turns]
