class_name RidePoses
extends RefCounted
## How the body stands, leans, sits and holds on when it rides something else than skis, and
## where that thing is: under the feet, under the arm, on the back or on a rope.
##
## Whoever stands sideways has a toe side and a heel side. Every pose is therefore told from the
## board: out over the toes, along to the tail, front hand, rear hand. Which foot is in front
## turns it all round. Sitting on a sledge is in SledgePoses.

## Numbers that make up a pose, in metres and radians. OUT and ALONG: where the hips are, towards
## the toes and the tail. FOLD: hips tipped forward, BEND: and the back. OPEN: hips turned from
## across the board to where it goes, TURN: and the chest a little more. Hands are measured from
## the shoulders.
enum {HEIGHT, OUT, ALONG, FOLD, BEND, OPEN, TURN, FRONT_X, FRONT_Y, FRONT_Z, REAR_X, REAR_Y, REAR_Z}

const CRUISE: Array[float] = [
	0.760, 0.00, 0.01, 0.30, 0.22, 0.30, 0.38, 0.42, -0.30, -0.14, 0.42, -0.30, -0.04
]
const TOE_SIDE: Array[float] = [
	0.690, 0.10, 0.00, 0.02, -0.16, 0.10, 0.22, 0.46, -0.06, -0.10, 0.40, -0.34, -0.16
]
const HEEL_SIDE: Array[float] = [
	0.610, -0.16, 0.02, 0.40, 0.30, 0.46, 0.40, 0.44, -0.10, -0.26, 0.42, -0.02, -0.34
]
const TUCKED: Array[float] = [
	0.560, 0.00, -0.02, 0.62, 0.62, 0.34, 0.36, 0.24, -0.30, -0.30, 0.20, -0.42, 0.10
]
const PRESSING: Array[float] = [
	0.720, 0.00, 0.17, 0.16, 0.06, 0.34, 0.36, 0.52, 0.02, -0.06, 0.52, -0.02, 0.02
]
const PUSHING: Array[float] = [
	0.830, 0.03, -0.15, 0.30, 0.22, 0.85, 0.45, 0.34, -0.36, -0.12, 0.34, -0.36, -0.08
]
const STANDING: Array[float] = [
	0.840, -0.02, 0.00, 0.14, 0.14, 0.12, 0.14, 0.34, -0.40, -0.08, 0.34, -0.40, -0.08
]
const SURFING: Array[float] = [
	0.720, 0.00, 0.05, 0.26, 0.14, 0.42, 0.42, 0.54, -0.08, -0.12, 0.56, -0.06, 0.06
]
const SURF_TOE: Array[float] = [
	0.650, 0.09, 0.04, 0.10, -0.06, 0.20, 0.30, 0.56, 0.06, -0.10, 0.48, -0.32, -0.06
]
const SURF_HEEL: Array[float] = [
	0.600, -0.13, 0.05, 0.50, 0.32, 0.62, 0.50, 0.50, -0.20, -0.20, 0.54, 0.10, -0.12
]
const IN_AIR: Array[float] = [
	0.600, 0.00, 0.00, 0.42, 0.34, 0.24, 0.30, 0.54, -0.02, -0.10, 0.54, -0.04, -0.02
]

const FEET := 0.26  # from the middle of the board to each foot
const DECK := {Gear.Kind.BOARD: 0.036, Gear.Kind.SURFER: 0.032}
const HALF_WIDE := {Gear.Kind.BOARD: 0.125, Gear.Kind.SURFER: 0.20}
const HALF_LONG := 0.55
const SPLAY := [0.26, 0.16]  # front and rear foot turned outwards
const SIT_AFTER := 2.4  # seconds

var body: RiderBody
var rider: Rider
var sledge: SledgePoses
var node: MeshInstance3D
## Where the gear lies on the snow, along the way it goes, in the space of the figure.
var lies := Transform3D.IDENTITY
var tilt := 0.0  # radians, positive onto its right edge
## Where the model is drawn, in the space of the figure.
var goal := Transform3D.IDENTITY

var _gear: Gear
var _look := -1
var _was_switch := false
var _pose: Array[float] = CRUISE.duplicate()
var _from := Transform3D.IDENTITY  # where the gear was before the last change
var _shown := Transform3D.IDENTITY
var _hop := 0.0  # how high to jump onto the board
var _stop := 0.0
var _sit := 0.0
var _free := 0.0  # 1 when the rear foot is out of its binding
var _grab := {}  # name: how far the hand is there
var _shuv := 0.0
var _spin := 0.0
var _spun := 0.0


func _init(of: RiderBody) -> void:
	body = of
	rider = of.rider
	sledge = SledgePoses.new(self)
	node = MeshInstance3D.new()
	node.material_override = Kit.material("sky")
	node.visible = false
	body._frame.add_child(node)


## 1 with the left foot in front, facing right. -1 the other way around.
func side() -> float:
	return -1.0 if rider.is_goofy != rider.skiing.is_switch else 1.0


## Whether the pose comes from here now.
func takes_over() -> bool:
	if _gear.kind == Gear.Kind.SKIS or rider.on_skates:
		return false
	var state := rider.state
	if state == Rider.State.RIDE:
		return rider.lift.plan.kind == "chair"
	return state == Rider.State.SKI or state == Rider.State.AIR or state == Rider.State.GLIDE


## First thing in every picture: has something been changed?
func begin(delta: float) -> void:
	if rider.gear != _gear or int(Journey.settings.gear_look) != _look:
		_wear()
	var now := rider.skiing.is_switch
	if now != _was_switch:
		_was_switch = now
		_turn_round()
	_spin = lerpf(_spin, (rider.spin - _spun) / maxf(delta, 0.001), 1.0 - exp(-9.0 * delta))
	_spun = rider.spin


func _wear() -> void:
	var is_new := _gear != null and _gear != rider.gear
	_gear = rider.gear
	_look = int(Journey.settings.gear_look)
	_was_switch = rider.skiing.is_switch
	node.visible = not _gear.looks.is_empty()
	if node.visible:
		node.mesh = Kit.mesh(_gear.looks[_look % _gear.looks.size()])
	if is_new:
		body.fade_from_here(0.45)
		_hop = 0.22 if rider.state == Rider.State.SKI else 0.0
		body.wear_skis()


## The other foot is in front from now on. What you see stays where it is, only the words for it
## change: ahead is behind, left is right.
func _turn_round() -> void:
	if absf(wrapf(body._whirled.x, -PI, PI)) > PI / 2.0:
		body._whirled.x = wrapf(body._whirled.x + PI, -PI, PI)
	else:
		body.basis = body.basis * Basis(Vector3.UP, PI)
		body._roll = -body._roll
	body._skid = wrapf(body._skid, -PI / 2.0, PI / 2.0)
	if body._fade < 1.0:
		body.fade_from_here(0.35)
	var turn := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for i in body._old.size():
		body._old[i] = turn * body._old[i]
	_from = turn * _from


## The rider does something else from now on.
func change(from: Rider.State, to: Rider.State) -> void:
	_from = _shown
	var is_new_on := from == Rider.State.WALK and to == Rider.State.SKI
	_hop = 0.24 if is_new_on else 0.0
	if is_new_on:
		body._fade_time = 0.42
		if _gear.kind == Gear.Kind.BOARD:
			Soundscape.hit("strap", rider.position, 0.5)
	if to == Rider.State.FALL:
		sledge.let_go()
	if to != Rider.State.WALK and to != Rider.State.WAIT:
		sledge.untie()


## How far the board points away from where it goes, in radians. usual: what skis would do.
func yaw_for(usual: float) -> float:
	if not _gear.is_sideways():
		return 0.0 if rider.braking and _gear.kind == Gear.Kind.SLEDGE else usual
	if rider.state != Rider.State.SKI or rider.skiing.is_leafing:
		return 0.0
	if rider.braking:
		return side() * 1.32
	var fall := body.basis.transposed() * Vector3.DOWN
	if rider.skiing.rests > 0.15 and Vector2(fall.x, fall.z).length() > 0.10:
		# Standing on a slope: the board across it, the toes pointing down.
		var across := atan2(-fall.x, -fall.z) + side() * PI / 2.0
		return wrapf(across - body._skid, -PI, PI) + body._skid
	return usual


func pose(delta: float) -> void:
	body.figure.has_poles = false
	body.figure.knees = [Vector3.ZERO, Vector3.ZERO]
	body.figure.elbows = [Vector3.ZERO, Vector3.ZERO]
	var floats := rider.state != Rider.State.SKI
	body._air = move_toward(body._air, 1.0 if floats else 0.0, delta * 7.0)
	if _gear.kind == Gear.Kind.SLEDGE:
		sledge.pose(delta)
		return
	match rider.state:
		Rider.State.RIDE:
			_sit_on_chair()
		Rider.State.GLIDE:
			_hang()
		_:
			_stand_sideways(delta)


# --- Sideways on a board -------------------------------------------------------------------------


func _stand_sideways(delta: float) -> void:
	var s := side()
	var skiing := rider.skiing
	var air := body._air
	var roll := body._roll
	var fast := rider.speed()
	var is_surfer := _gear.kind == Gear.Kind.SURFER
	var on_edge := clampf(roll * s / (_gear.lean * 0.72), -1.0, 1.0)
	var is_still := skiing.rests > 0.15
	_stop = _near(_stop, 1.0 if rider.braking or is_still else 0.0, 7.0, delta)
	_sit = _near(_sit, 1.0 if skiing.rests > SIT_AFTER and air == 0.0 else 0.0, 5.0, delta)
	var pushes := rider.is_pushing and fast < _gear.push_speed and air == 0.0
	_free = _near(_free, 1.0 if pushes else 0.0, 7.0, delta)
	_choose_pose(on_edge, is_surfer, is_still, delta)

	var skid := body._skid
	tilt = roll * 1.22 * cos(skid) - s * _stop * 0.38 * float(rider.state == Rider.State.SKI)
	lies = on_snow(skid, tilt, HALF_LONG, HALF_WIDE[_gear.kind])
	var press := float(skiing.press)
	if press != 0.0 and air == 0.0:
		lies = lies * Transform3D(Basis(Vector3.RIGHT, -0.20 * press), Vector3(0.0, 0.075, 0.0))
	var toes := lies.basis * Vector3(s, 0.0, 0.0)

	# Hips over the board, leaning into the turn, or the board under the hips.
	var height := clampf(_pose[HEIGHT] + body._hips.at.y + jump_on(), 0.38, 0.97)
	var upright := body.basis.transposed() * Vector3.UP
	var lean := Vector3(sin(roll), cos(roll), 0.0)
	lean = lean.lerp(upright, 1.0 - smoothstep(1.0, 6.0, fast)).normalized()
	lean.z += 0.30 * _stop * smoothstep(2.0, 8.0, fast) - 0.10 * _stop
	var along := _pose[ALONG] * (-1.0 if press > 0.0 else 1.0)
	var hips := lies.origin + lean * height + toes * _pose[OUT] + lies.basis.z * along
	hips += Vector3(body._hips.at.x, 0.0, body._hips.at.z)
	var hung := Vector3(0.0, 0.90 + body._hips.at.y * 0.3, 0.0)
	hips = hips.lerp(hung, air)
	hips = hips.lerp(lies.origin - toes * 0.52 + Vector3.UP * 0.15, _sit)
	if _sit > 0.1:
		body.figure.knees = [Vector3.UP + toes * 0.3, Vector3.UP + toes * 0.3]
	if air > 0.0:
		lies = lies.interpolate_with(_board_in_air(hips, s), air)
	_put_feet(s, delta)
	_set_trunk(hips, s, skid, roll * (1.0 - air))
	_reach_out(s, on_edge * (1.0 - air), roll, air)
	body.figure.solve_limbs()
	goal = lies * Transform3D(Basis(Vector3.UP, _shuv), Vector3.ZERO)
	if _gear.kind == Gear.Kind.BOARD and s < 0.0:
		goal = goal * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)


func _choose_pose(on_edge: float, is_surfer: bool, is_still: bool, delta: float) -> void:
	var base := SURFING if is_surfer else CRUISE
	if rider.state == Rider.State.AIR:
		base = IN_AIR
	elif rider.skiing.press != 0:
		base = PRESSING
	elif is_still:
		base = STANDING
	elif rider.tucked:
		base = TUCKED
	elif _free > 0.5:
		base = PUSHING
	var edge := SURF_TOE if is_surfer else TOE_SIDE
	if on_edge < 0.0:
		edge = SURF_HEEL if is_surfer else HEEL_SIDE
	var much := absf(on_edge) if rider.state == Rider.State.SKI else 0.0
	var quick := 1.0 - exp(-10.0 * delta)
	for i in _pose.size():
		_pose[i] = lerpf(_pose[i], lerpf(base[i], edge[i], much), quick)


func _put_feet(s: float, delta: float) -> void:
	var figure := body.figure
	var deck: float = DECK[_gear.kind]
	var front := 0 if s > 0.0 else 1
	_shuv = _spin_board(delta)
	var lifted := 0.13 * absf(sin(_shuv * 0.5)) + jump_on() * 0.8
	for i in 2:
		var ahead := i == front
		figure.feet[i] = lies * _in_binding(ahead, s, deck + lifted)
	if _free > 0.01:
		# The rear foot steps beside the board, pushes back and swings forward again.
		var rear := 1 - front
		var beat := fposmod(rider.skiing.stroke, 1.0)
		var foot := Vector3(s * 0.25, 0.0, 0.0)
		var pitch := 0.0
		if beat < 0.5:
			foot.z = lerpf(-0.20, 0.56, beat * 2.0)
			pitch = -0.6 * smoothstep(0.6, 1.0, beat * 2.0)
		else:
			var t := beat * 2.0 - 1.0
			foot = Vector3(
				s * 0.23, sin(t * PI) * 0.16, lerpf(0.56, -0.20, smoothstep(0.0, 1.0, t))
			)
			pitch = lerpf(-0.6, 0.25, t)
		var turn := Basis(Vector3.UP, -s * 0.25) * Basis(Vector3.RIGHT, pitch)
		var there := lies * Transform3D(turn, foot)
		figure.feet[rear] = figure.feet[rear].interpolate_with(there, _free)


## A foot's place on the board. ahead: the one in front. s: see side().
func _in_binding(ahead: bool, s: float, high: float) -> Transform3D:
	var open: float = SPLAY[0] if ahead else -SPLAY[1]
	if _gear.kind == Gear.Kind.SURFER:
		open += 0.20 if ahead else 0.12
	return Transform3D(
		Basis(Vector3.UP, s * (open - PI / 2.0)), Vector3(0.0, high, -FEET if ahead else FEET)
	)


func _set_trunk(hips: Vector3, s: float, skid: float, roll: float) -> void:
	var figure := body.figure
	var open := lerpf(_pose[OPEN], 0.0, _sit)
	var yaw := s * (open - PI / 2.0) + skid * lerpf(0.55, 0.9, _stop)
	var spin := clampf(-_spin * 0.05, -0.4, 0.4) if rider.state == Rider.State.AIR else 0.0
	figure.hips = Transform3D(
		(
			Basis(Vector3.BACK, -roll * 0.50)
			* Basis(Vector3.UP, yaw)
			* Basis(Vector3.RIGHT, -lerpf(_pose[FOLD], -0.10, _sit))
		),
		hips
	)
	var chest := lerpf(_pose[TURN], 0.0, _sit) * s - skid * 0.25 * (1.0 - _stop) + spin
	figure.bend = Vector3(
		lerpf(_pose[BEND], 0.42, _sit) - body._hips.at.y * 0.8 + sin(body._time * 1.7) * 0.012,
		chest,
		-body._arms.at.x * 0.5 + s * _pose[ALONG] * 0.8 * float(rider.skiing.press)
	)
	# Eyes where it goes, over the front shoulder. Standing still they wander.
	var ahead := -s * 0.16 - roll * 0.30
	var free := 1.0 - smoothstep(0.4, 2.0, rider.speed())
	var down := yaw + sin(body._time * 0.53) * 0.45 + sin(body._time * 0.31 + 1.0) * 0.35
	var look := lerp_angle(ahead, down, free * float(rider.state == Rider.State.SKI))
	var most := 1.15  # no neck turns further
	var from := yaw + chest
	look = from + clampf(wrapf(look - from, -PI, PI), -most, most)
	figure.look = Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, -0.06)
	figure.look = Basis(Vector3.BACK, -roll * 0.22) * figure.look
	figure.solve_trunk()


func _reach_out(s: float, on_edge: float, roll: float, air: float) -> void:
	var figure := body.figure
	var from := figure.shoulders()
	var front := 0 if s > 0.0 else 1
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var k := FRONT_X if i == front else REAR_X
		var hand := Vector3(out * _pose[k], _pose[k + 1], _pose[k + 2])
		hand += body._arms.at * 1.1
		if rider.speed() > 1.0:
			var wave := sin(body._time * 2.1 + i * 2.4)
			hand += Vector3(0.0, 0.022 * wave, 0.015 * wave)
		if _free > 0.0:
			var swing := sin(rider.skiing.stroke * TAU + (0.0 if i == front else PI))
			hand += Vector3(0.0, 0.05, swing * 0.22) * _free
		if _sit > 0.0:
			# One hand in the snow behind, the other one on the knee.
			var rest := (
				Vector3(out * 0.40, -0.52, 0.22)
				if i != front
				else Vector3(out * 0.16, -0.30, -0.36)
			)
			hand = hand.lerp(rest, _sit)
		figure.hands[i] = from * hand
		figure.poles[i] = from.basis * Vector3(out * 0.2, -1.0, -0.2)
	# In a hard turn the inside hand strokes the snow.
	var low := smoothstep(0.62, 0.95, absf(on_edge)) * (1.0 - _sit) * (1.0 - _stop)
	if low > 0.0:
		var i := 1 - front if on_edge > 0.0 else front
		var shoulder := figure.hands[i].lerp(from.origin, 0.6)
		var snow := Vector3(shoulder.x + signf(roll) * 0.34, 0.03, shoulder.z + 0.10)
		figure.hands[i] = figure.hands[i].lerp(snow, low)
	if air > 0.0:
		_hold_board(s, front)


## Where the hands go and what the board does when somebody grabs it.
func _hold_board(s: float, front: int) -> void:
	var figure := body.figure
	for id: String in _grab:
		var much: float = _grab[id]
		if much < 0.01:
			continue
		var i := front
		var at := Vector3.ZERO
		match id:
			"Indy":
				i = 1 - front
				at = Vector3(s * 0.135, 0.02, 0.06)
			"Melon":
				at = Vector3(-s * 0.135, 0.02, -0.04)
			"Method":
				at = Vector3(-s * 0.135, 0.02, -0.12)
			"Stalefish":
				i = 1 - front
				at = Vector3(-s * 0.135, 0.02, 0.10)
			"Nose Grab":
				at = Vector3(0.0, 0.03, -0.70)
			"Tail Grab":
				i = 1 - front
				at = Vector3(0.0, 0.03, 0.70)
			"Rail Grab":
				i = 1 - front
				at = Vector3(s * 0.20, 0.02, 0.02)
			_:
				if id == "Soul Arch":
					var up := figure.shoulders()
					for k in 2:
						var out := -1.0 if k == 0 else 1.0
						var high := up * Vector3(out * 0.34, 0.48, 0.06)
						figure.hands[k] = figure.hands[k].lerp(high, much)
				continue
		figure.hands[i] = figure.hands[i].lerp(lies * at, much)
		# The free arm goes up and out.
		var free := figure.shoulders() * Vector3(-0.50 if i == 1 else 0.50, 0.30, 0.10)
		figure.hands[1 - i] = figure.hands[1 - i].lerp(free, much * 0.9)


## Under the hips, pulled up, and turned the way the grab wants it.
func _board_in_air(hips: Vector3, s: float) -> Transform3D:
	var delta := body.get_process_delta_time()
	var now := rider.tricks.grab if rider.grabbing else ""
	for id: String in _grab:
		if id != now:
			_grab[id] = move_toward(_grab[id], 0.0, delta * 6.0)
	if now != "":
		_grab[now] = move_toward(_grab.get(now, 0.0), 1.0, delta * 6.0)
	var legs := _pose[HEIGHT] + body._arms.at.y * 0.3
	var at := Vector3(-s * 0.03, -legs, 0.02)
	var turn := Vector3(0.06, 0.0, 0.0)  # nose up, to the left, onto the left edge
	for id: String in _grab:
		var much := smoothstep(0.0, 1.0, _grab[id])
		match id:
			"Indy", "Rail Grab":
				at += Vector3(s * 0.05, 0.17, 0.0) * much
				turn += Vector3(0.10, 0.0, -s * 0.30) * much
			"Melon":
				at += Vector3(-s * 0.02, 0.18, -0.04) * much
				turn += Vector3(-0.05, s * 0.35, s * 0.35) * much
			"Method":
				at += Vector3(-s * 0.30, 0.20, 0.02) * much
				turn += Vector3(0.0, s * 0.30, s * 1.05) * much
			"Stalefish":
				at += Vector3(-s * 0.06, 0.17, 0.04) * much
				turn += Vector3(0.10, -s * 0.30, s * 0.35) * much
			"Nose Grab":
				at += Vector3(0.0, 0.14, 0.10) * much
				turn += Vector3(0.55, 0.0, 0.0) * much
			"Tail Grab":
				at += Vector3(0.0, 0.14, -0.10) * much
				turn += Vector3(-0.50, 0.0, 0.0) * much
	return Transform3D(Basis.from_euler(turn), hips + at)


## A powder surfer is not tied to the feet: it can whirl round under them.
func _spin_board(delta: float) -> float:
	var on := rider.grabbing and rider.tricks.grab == "Shuv-it" and rider.state == Rider.State.AIR
	if on:
		return _shuv + 11.0 * delta
	var whole := ceilf(_shuv / TAU - 0.05) * TAU
	var now := move_toward(_shuv, whole, 14.0 * delta)
	return 0.0 if now >= whole else now


# --- Hanging and sitting -------------------------------------------------------------------------


## Under the wing: across below both feet, dangling.
func _hang() -> void:
	var figure := body.figure
	var hips := Vector3(0.0, 0.90 + body._hips.at.y * 0.3, 0.0)
	if _gear.kind == Gear.Kind.SURFER:
		on_back()
	var sway := sin(body._time * 1.9) * 0.05
	var dive := 0.40 if rider.tucked else 0.0
	lies = Transform3D(
		Basis.from_euler(Vector3(0.10 + sway - dive, PI / 2.0, 0.0)),
		(
			hips
			+ Vector3(
				sway * 0.4 - body._arms.at.x * 0.3, -0.60, -0.40 + dive + body._arms.at.z * 0.8
			)
		)
	)
	var is_board := _gear.kind == Gear.Kind.BOARD
	for i in 2:
		if is_board:
			figure.feet[i] = lies * _in_binding(i == 0, 1.0, DECK[Gear.Kind.BOARD])
		else:
			var kick := sin(body._time * 1.9 + i * 2.2) * 0.03
			var foot := Vector3(-0.11 if i == 0 else 0.11, -0.60, -0.42 + dive + kick)
			figure.feet[i] = Transform3D(Basis(Vector3.RIGHT, 0.14 + kick), hips + foot)
	hang_from_lines(hips, dive)
	if is_board:
		goal = lies


## The harness holds the hips, the hands hold the brakes. Pulls the one on the side of the turn.
func hang_from_lines(hips: Vector3, dive: float) -> void:
	var figure := body.figure
	figure.hips = Transform3D(Basis(Vector3.RIGHT, -dive * 0.7), hips)
	figure.bend = Vector3(-0.03 + dive * 0.6, 0.0, -body._arms.at.x * 0.8)
	var aside := clampf(rider.bank * -0.55, -0.6, 0.6)
	figure.look = Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, -0.18)
	figure.solve_trunk()
	var from := figure.shoulders()
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		var pull := clampf(rider.bank * out, 0.0, 1.0) * 0.42
		if Input.is_action_pressed("trick"):
			pull = 0.5
		var hand := Vector3(out * (0.30 + pull * 0.15), 0.30 - pull, -0.10 - pull * 0.12)
		figure.hands[i] = from * (hand + body._arms.at)
		figure.poles[i] = Vector3.DOWN
	figure.solve_limbs()


## On the chair the board hangs from the front foot. The other one is out and rests on it.
func _sit_on_chair() -> void:
	var figure := body.figure
	var t := body._time
	sit_down(Vector3(0.0, 0.56 + body._hips.at.y * 0.3, 0.0))
	var front := 0 if side() > 0.0 else 1
	var out := -1.0 if front == 0 else 1.0
	var kick := sin(t * 1.3) * 0.05
	var foot := Transform3D(
		Basis(Vector3.RIGHT, 0.10 + kick) * Basis(Vector3.UP, -out * 0.25),
		figure.hips.origin + Vector3(out * 0.12, -0.44, -0.40 + kick)
	)
	if _gear.kind == Gear.Kind.BOARD:
		figure.feet[front] = foot
		lies = foot * _in_binding(front == 0, 1.0, DECK[Gear.Kind.BOARD]).affine_inverse()
		goal = lies
		figure.feet[1 - front] = Transform3D(
			foot.basis, figure.hips.origin + Vector3(-out * 0.13, -0.42 - kick * 0.3, -0.36)
		)
	else:
		# Across the lap, held with both hands.
		goal = Transform3D(
			Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, 0.25),
			figure.hips.origin + Vector3(0.0, 0.17, -0.30)
		)
		for i in 2:
			var aside := -1.0 if i == 0 else 1.0
			figure.hands[i] = goal.origin + Vector3(aside * 0.26, 0.05, -0.12)
	figure.solve_limbs()


func sit_down(hips: Vector3) -> void:
	var figure := body.figure
	var t := body._time
	figure.hips = Transform3D(Basis.IDENTITY, hips)
	figure.bend = Vector3(0.03 + sin(t * 1.7) * 0.012, sin(t * 0.4) * 0.08, 0.0)
	var aside := sin(t * 0.53) * 0.40 + sin(t * 0.31 + 1.0) * 0.40
	figure.look = Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, -0.08)
	figure.solve_trunk()
	var from := figure.shoulders()
	for i in 2:
		var out := -1.0 if i == 0 else 1.0
		figure.feet[i] = Transform3D(
			Basis(Vector3.RIGHT, 0.12), hips + Vector3(out * 0.12, -0.44, -0.40)
		)
		figure.hands[i] = from * Vector3(out * 0.20, -0.42, -0.26)
		figure.poles[i] = Vector3.DOWN


# --- On foot -------------------------------------------------------------------------------------


## After the body has got its walking pose: take the gear along.
func carry(delta: float) -> void:
	if _gear.kind == Gear.Kind.SKIS or rider.on_skates:
		return
	body._air = 0.0
	if _gear.kind == Gear.Kind.SLEDGE and sledge.pull(delta):
		return
	if rider.climbing or _gear.kind == Gear.Kind.SLEDGE:
		on_back()
		return
	# Under the right arm: on its long side, the deck against the hip, the nose a little up.
	var figure := body.figure
	var chest := figure.bones[Figure.CHEST]
	var hips := figure.bones[Figure.HIPS]
	var is_wide := _gear.kind == Gear.Kind.SURFER
	var at := (hips * Vector3(0.285, 0.0, 0.0)).lerp(chest * Vector3(0.285, 0.0, 0.0), 0.35)
	var flat := hips.basis.slerp(chest.basis, 0.3)
	goal = Transform3D(
		flat * Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, PI / 2.0),
		at + Vector3(0, 0.04, 0.03)
	)
	var half := 0.20 if is_wide else 0.13
	figure.hands[1] = goal * Vector3(-half, -0.03, -0.03)
	figure.elbows[1] = flat * Vector3(0.9, -0.1, 0.5)
	figure.poles[1] = goal.basis * Vector3(0.2, -1.0, 0.0)
	figure.solve_limbs()


## Upright on the backpack.
func on_back() -> void:
	var chest := body.figure.bones[Figure.CHEST]
	if _gear.kind == Gear.Kind.SLEDGE:
		var up := Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, PI)
		goal = chest * Transform3D(up, Vector3(0.0, 0.10, 0.30))
		return
	var turn := Basis(Vector3.BACK, 0.20) * Basis(Vector3.RIGHT, PI / 2.0)
	goal = chest * Transform3D(turn, Vector3(0.0, 0.12, 0.30))


# --- Falling -------------------------------------------------------------------------------------


## The body tumbles by itself. Both feet are tied to a snowboard, everything else goes its own way.
func fall(delta: float) -> void:
	if _gear.kind == Gear.Kind.BOARD:
		var figure := body.figure
		var way := (figure.feet[0].origin - figure.feet[1].origin).normalized()
		var up := figure.feet[0].basis.y + figure.feet[1].basis.y
		up = (up - way * up.dot(way)).normalized()
		var middle := (figure.feet[0].origin + figure.feet[1].origin) * 0.5
		lies = Transform3D(Basis(up.cross(-way), up, -way), middle)
		for i in 2:
			figure.feet[i] = lies * _in_binding(i == 0, 1.0, DECK[Gear.Kind.BOARD])
		goal = lies
	elif _gear.kind != Gear.Kind.SKIS:
		sledge.run_away(delta)


# --- Drawing -------------------------------------------------------------------------------------


## Last thing in every picture. The gear flies from where it was to where it belongs now.
func show(delta: float) -> void:
	node.visible = _gear.kind != Gear.Kind.SKIS and not rider.on_skates
	sledge.show_rope(node.visible)
	if not node.visible:
		return
	_hop = move_toward(_hop, 0.0, delta * 0.55)
	_shown = goal
	if body._fade > 0.0:
		var t := smoothstep(0.0, 1.0, body._fade)
		_shown = goal.interpolate_with(_from, t)
		_shown.origin += Vector3(0.12, 0.10, 0.0) * sin(t * PI)
	node.transform = _shown


## Where the gear was drawn last, in the space of the figure.
func shown() -> Transform3D:
	return _shown


## Whether it runs over snow right now, and leaves marks and throws powder.
func is_on_snow() -> bool:
	return rider.state == Rider.State.SKI and rider.land.deck_at(rider.position) == null


## The middle of the board or sledge in the world, along its own axes.
func in_world() -> Transform3D:
	return body._frame.global_transform * lies


func keep() -> void:
	_from = _shown


## Up and onto it, once. 0 as long as nobody gets on.
func jump_on() -> float:
	if _hop <= 0.0:
		return 0.0
	return sin(minf(body._fade, 1.0) * PI) * 0.16


## Lying on the snow. yaw: how far it is turned away from straight on. tilt: onto its edge.
func on_snow(yaw: float, edge: float, half_long: float, half_wide: float) -> Transform3D:
	var place := body._frame.global_transform
	var ahead := (place.basis * Vector3(-sin(yaw), 0.0, -cos(yaw))).normalized()
	var at := body._on_floor(place.origin)
	var tip := body._on_floor(at + ahead * half_long)
	var tail := body._on_floor(at - ahead * half_long)
	at.y = maxf(at.y, (tip.y + tail.y) * 0.5)
	var deck := rider.land.deck_at(rider.position)
	var up := Vector3.UP if deck else rider.land.normal_at(at.x, at.z, 0.8)
	var flat := Basis.looking_at(tip - tail, up) * Basis(Vector3.BACK, -edge)
	var out := Transform3D(
		place.basis.orthonormalized().transposed() * flat, place.affine_inverse() * at
	)
	out.origin.y += sin(absf(edge)) * half_wide * 0.72 - 0.012
	return out


static func _near(now: float, to: float, quick: float, delta: float) -> float:
	return move_toward(lerpf(now, to, 1.0 - exp(-quick * delta)), to, delta * 0.2)
