class_name Skiing
extends RefCounted
## How skis, boards and sledges run over snow: gravity pulls them down the slope, edges turn
## sideways speed into forward speed, and snow and air hold them back. The numbers of each are in
## Gear.

const FASTEST := 34.0
const STEEP := 0.30  # metres down per metre: here a slow snowboard slides down on its edge
const LEAF := 3.4  # metres per second to either side while it does

## What sliding sideways on purpose is called: on skis, snowboard, surfer and sledge.
const DRIFTS: Array[String] = ["Powder Drift", "Powder Slash", "Slash", "Heel Drift"]

var turning := 0.0  # radians per second
## Rides with the other foot in front than usual.
var is_switch := false
## On a snowboard: weight on the tail (-1) or on the nose (1) with the other end in the air.
var press := 0
var is_leafing := false  # slides down on one edge, to and fro
var stroke := 0.0  # counts the pushes of the free foot on the flat
var rests := 0.0  # seconds without moving

var rider: Rider
var land: Land

var _drift_time := 0.0
var _turn := Chase.new()
var _hard_time := 0.0  # seconds in a turn as hard as possible
var _hard_side := 0.0
var _since_hard := 9.0


func _init(of: Rider) -> void:
	rider = of
	land = of.land


## One step over the snow. steer: where to, flat, up to 1 long. deck: what the rider stands on, or
## null for snow.
func step(delta: float, steer: Vector3, deck: Land.Deck) -> void:
	var at := rider.position
	var form := land.round_at(at.x, at.z)
	var ground := Vector3(-form.y, 1.0, -form.z).normalized() if deck == null else Vector3.UP
	rider._lean(ground, 12.0, delta)
	var gear := rider.gear
	var cover := land.cover_at(at.x, at.z)
	var pull := Vector3.DOWN * Rider.GRAVITY
	pull -= ground * pull.dot(ground)
	rider.velocity += pull * delta

	var ahead := rider.forward()
	ahead = (ahead - ground * ahead.dot(ground)).normalized()
	var side := ahead.cross(ground).normalized()
	var fast := rider.velocity.dot(ahead)
	var slip := rider.velocity.dot(side)
	var holds := Input.is_action_pressed("trick") and absf(fast) > 5.0
	rider.drifting = holds and (gear.kind != Gear.Kind.BOARD or _is_across(steer))
	press = 0 if rider.drifting or not holds else (1 if rider.tucked else -1)
	var off := _choose_turn(fast, pull, steer, delta)
	rider.heading += turning * delta
	# Lean as far as the turn needs.
	var lies := clampf(-turning * maxf(fast, 0.0) / gear.carve * 1.15, -1.0, 1.0)
	rider.bank = lerpf(rider.bank, lies, 1.0 - exp(-9.0 * delta))

	# Edges: sideways speed is turned into forward speed, less so in a drift or on ice.
	var grip := gear.grip_slide if rider.drifting else lerpf(gear.grip, gear.grip_ice, cover.b)
	var kept := slip * exp(-grip * delta)
	# Turning keeps most of the energy; a drift scrubs more of it off.
	var saved := (slip * slip - kept * kept) * (0.60 if rider.drifting else 0.90)
	if is_leafing:
		saved = 0.0  # scraping down on one edge is not a turn, or it would never go back
	fast = (1.0 if fast >= 0.0 else -1.0) * sqrt(fast * fast + saved)
	slip = kept
	# Snow and air slow you down, stone much more.
	var rub := lerpf(gear.rub_deep, gear.rub_firm, cover.g)
	rub = lerpf(lerpf(rub, 0.22, cover.r), gear.rub_ice, cover.b)
	var drag := gear.drag_tucked if rider.tucked else gear.drag
	fast = move_toward(
		fast,
		0.0,
		(rub * Rider.GRAVITY + gear.brake * float(rider.braking) + drag * fast * fast) * delta
	)
	# On the flat, push with the poles or a foot.
	var push := steer.length()
	var uphill := -pull.dot(ahead) / Rider.GRAVITY
	rider.is_pushing = push > 0.3 and absf(off) < 1.2 and fast < gear.push_speed and uphill > -0.08
	if rider.is_pushing and uphill < 0.13:
		fast += gear.push * push * (1.0 - fast / gear.push_speed * 0.6) * _beat(delta) * delta
		fast += uphill * Rider.GRAVITY * delta
	is_leafing = gear.kind == Gear.Kind.BOARD and _wants_to_leaf(fast, steer, pull)
	if is_leafing:
		# Across the slope on one edge: down slowly, and to whichever side the stick says.
		slip = move_toward(slip, signf(side.dot(pull)) * 1.7, 9.0 * delta)
		# Going back is pushed harder than going on, or a hollow would hold the board.
		var want := steer.dot(ahead) * LEAF
		fast = move_toward(fast, want, (7.0 if want * fast > 0.0 else 15.0) * delta)
	elif push < 0.15 and absf(fast) < 0.9 and absf(slip) < 0.9:
		# Standing still on a slope: edges hold you.
		fast = 0.0
		slip = 0.0
	rests = rests + delta if fast == 0.0 and slip == 0.0 else 0.0
	rider.skid = side * slip
	rider.velocity = (ahead * fast + side * slip).limit_length(FASTEST)
	rider.position += rider.velocity * delta
	if fast < -1.0 and gear.kind == Gear.Kind.BOARD:
		_go_backwards()
	_count_drift(slip, off, delta)
	_count_turns(delta)


## A snowboard has two noses: rolling backwards only means that the other foot is in front now.
func _go_backwards() -> void:
	is_switch = not is_switch
	rider.turn_label()


## Pushing with one foot comes in strokes, with poles it is even.
func _beat(delta: float) -> float:
	if rider.gear.kind == Gear.Kind.SKIS:
		return 1.0
	stroke += delta * 1.15
	var beat := sin(stroke * TAU)
	return 0.35 + 1.5 * maxf(beat, 0.0)


## Slow, steep, and the stick points across the slope or up: then nobody turns the nose downhill.
func _wants_to_leaf(fast: float, steer: Vector3, pull: Vector3) -> bool:
	if steer.length() < 0.3 or pull.length() < STEEP * Rider.GRAVITY * 0.9:
		return false
	var down := Vector3(pull.x, 0.0, pull.z).normalized()
	var is_slow := absf(fast) < (5.0 if is_leafing else 2.4)
	var fits := steer.normalized().dot(down)
	# Straight up means: I want to walk.
	return is_slow and fits > -0.8 and fits < (0.45 if is_leafing else 0.25)


## Slow and wanting to go uphill, or on a deck: carry on by foot.
func is_over(steer: Vector3, deck: Land.Deck) -> bool:
	if rider.speed() >= 2.6 or (is_leafing and deck == null):
		return false
	var push := steer.length()
	var rise := 0.0
	if push > 0.3:
		var form := land.round_at(rider.position.x, rider.position.z)
		rise = (form.y * steer.x + form.z * steer.z) / push
	return rise > 0.09 or deck != null


## How the skis turn, eased so that they draw curves and never corners. Returns how far the skier
## wants to turn altogether.
func _choose_turn(fast: float, pull: Vector3, steer: Vector3, delta: float) -> float:
	var push := steer.length()
	var off := 0.0
	var want := 0.0
	var gear := rider.gear
	var hard := gear.carve_slide if rider.drifting else gear.carve
	var most := minf(gear.quickest, hard / maxf(absf(fast), 1.0))
	if push > 0.15:
		off = wrapf(atan2(-steer.x, -steer.z) - rider.heading, -PI, PI)
		want = clampf(off * 3.4, -most, most) * minf(push * 1.15, 1.0)
		rider.braking = absf(off) > 2.2 and fast > 2.5  # pulling back: hockey stop
	elif fast > 4.0 and pull.length() > 1.0:
		# Hands off: the skis find their own way down.
		off = wrapf(atan2(-pull.x, -pull.z) - rider.heading, -PI, PI)
		want = clampf(off * 0.6, -0.5, 0.5) if absf(off) < 2.0 else 0.0
	if is_leafing:
		# The board lies across the slope, whichever end is in front.
		off = wrapf(atan2(-pull.x, -pull.z) + PI / 2.0 - rider.heading, -PI / 2.0, PI / 2.0)
		want = clampf(off * 4.0, -most, most)
		rider.braking = false
	if fast > 6.0 and absf(off) < 1.3:
		want = clampf(want + _look_out() * most, -most, most)
	if gear.flow > 0.0:
		# One edge for everything: it lets go first, lies flat for a moment, and then bites again.
		if turning == 0.0:
			_turn.jump(0.0)
		turning = _turn.step(want, gear.flow * (0.6 if rider.drifting else 1.0), delta)
	else:
		var answer := gear.answer * (1.3 if rider.drifting else 1.0)
		turning = lerpf(turning, want, 1.0 - exp(-answer * delta))
	return off if push > 0.15 else 0.0


## Whether the stick asks for a turn, and not for straight on.
func _is_across(steer: Vector3) -> bool:
	if steer.length() < 0.15:
		return false
	var off := absf(wrapf(atan2(-steer.x, -steer.z) - rider.heading, -PI, PI))
	return off > (0.12 if rider.drifting else 0.32)


## A tree straight ahead? Then the skis turn a little aside, -1 to the right, 1 to the left.
func _look_out() -> float:
	var velocity := rider.velocity
	var way := velocity.normalized()
	for t: float in [0.28, 0.55]:
		var at := rider.position + velocity * t
		var thing := land.touching(at, 1.5)
		if thing.z > 0.0:
			var to := Vector3(thing.x - rider.position.x, 0.0, thing.y - rider.position.z)
			var aside := way.cross(to).y  # positive when it stands to the left
			return (-0.55 if aside > 0.0 else 0.55) * (1.0 - t * 0.7)
	return 0.0


func _count_drift(slip: float, off: float, delta: float) -> void:
	if rider.drifting and absf(slip) + absf(off) * 4.0 > 1.4:
		_drift_time += delta
		rider.combo.hold()
		if _drift_time > 0.7:
			_drift_time = -0.9
			rider.combo.add(DRIFTS[rider.gear.kind], 120)
	elif press != 0:
		_drift_time += delta
		rider.combo.hold()
		if _drift_time > 0.8:
			_drift_time = -1.4
			rider.combo.add("Nose Press" if press > 0 else "Tail Press", 110)
	else:
		_drift_time = minf(_drift_time, 0.0) if rider.drifting else 0.0


## Long turns on one hard edge, and from one straight into the other.
func _count_turns(delta: float) -> void:
	var gear := rider.gear
	if not gear.is_sideways() or rider.speed() < 11.0:
		_hard_time = 0.0
		return
	_since_hard += delta
	var side := signf(rider.bank)
	if absf(rider.bank) < 0.88:
		_hard_time = 0.0
		return
	if side != _hard_side and _since_hard < 1.3 and gear.kind == Gear.Kind.SURFER:
		rider.combo.add("Cutback", 100)
	_hard_side = side
	_since_hard = 0.0
	var before := _hard_time
	_hard_time += delta
	if before < 0.9 and _hard_time >= 0.9 and gear.kind == Gear.Kind.BOARD:
		rider.combo.add("Eurocarve", 110)
