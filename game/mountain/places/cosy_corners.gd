class_name CosyCorners
extends Node3D
## Puts up what the player can enjoy: benches with a view, deck chairs, stalls with hot chocolate,
## and the bell on the highest summit. Every place is found from the places the world is made of:
## level ground close by, clear of runs, lifts, stairs, houses and trees.

const CLOTHS: Array[Color] = [Color("c8452f"), Color("e9b44c"), Color("3f7f95")]
const TRIES := 90
## Near which places: benches with a view, and stalls with deck chairs beside them.
const BENCHES: Array[String] = ["raven", "saddle", "owl", "sister", "lakeside", "pine_top", "crown"]
const STALLS: Array[String] = ["village", "midway", "lakeside", "highdeck"]
const PIVOT := 3.45  # height of the bell
const CLAPPER := 0.9  # metres from there to its end, and from there to the grip of the rope
const GRIP := 0.81

var things: Things
var bell := MeshInstance3D.new()

var _land: Land
var _taken: Array[Vector3] = []  # x, z and the radius around it
var _avoid: Array[Vector3] = []
var _clapper: MeshInstance3D
var _rope: MeshInstance3D
var _swing := 0.0  # radians
var _swinging := 0.0
var _knocks := Vector2.ZERO  # clapper: angle and speed
var _side := 1.0


func _ready() -> void:
	_land = things.land
	_note_what_is_there()
	_add_seats(_land.seats)
	_add_bell()
	for id in STALLS:
		if id in Land.places.pads:
			_add_stall(id)
	var benches: Array[Transform3D] = []
	for id in BENCHES:
		if id in Land.places.pads:
			var pad: Array = Land.places.pads[id]
			var spot := _find(Land.vec(pad), pad[3] * 0.4, pad[3] + 26.0, 2.0, 0.96)
			if spot != Vector3.INF:
				benches.append(Transform3D(_to_the_view(spot, Land.vec(pad)), spot))
	Kit.scatter(self, "bench", benches, 260.0)
	_add_seats(benches)
	# Others like the view, too.
	for i in range(0, benches.size(), 2):
		_land.seats.append(benches[i])


func _process(delta: float) -> void:
	_ring(delta)


## Lamps, racks and signs do not stop anybody, so the ground does not know about them.
func _note_what_is_there() -> void:
	for seat in _land.seats:
		_avoid.append(Vector3(seat.origin.x, seat.origin.z, 1.6))
	for flag: Dictionary in Land.places.flags:
		_avoid.append(Vector3(flag.p[0], flag.p[2], 2.2))
		_avoid.append(Vector3(flag.p[0] + 2.0, flag.p[2] + 2.0, 1.5))  # here players arrive
	var square: Array = Land.places.pads.village
	for i in 8:
		var a := i * TAU / 8.0
		_avoid.append(Vector3(square[0] + cos(a) * 21.0, square[2] + sin(a) * 15.0, 1.2))


func _to_the_view(at: Vector3, pad: Vector3) -> Basis:
	var out := at - pad
	return Basis(Vector3.UP, Things.best_view(_land, at, atan2(-out.x, -out.z)))


## A level spot between two distances from a place, with so much room around it. Vector3.INF when
## there is none.
func _find(middle: Vector3, near: float, far: float, room: float, level := 0.975) -> Vector3:
	for i in TRIES:
		var a := i * 2.39996
		var r := lerpf(near, far, float(i) / TRIES)
		var at := Vector3(middle.x + cos(a) * r, 0.0, middle.z + sin(a) * r)
		at.y = _land.height_at(at.x, at.z)
		if absf(at.y - middle.y) < 14.0 and _is_free(at, room, level):
			_taken.append(Vector3(at.x, at.z, room))
			return at
	return Vector3.INF


func _is_free(at: Vector3, room: float, level: float) -> bool:
	if _land.normal_at(at.x, at.z, room).y < level or _land.is_ice(at):
		return false
	var rock := _land.cover_at(at.x, at.z).r
	if rock > 0.15 or _land.touching(at, room).z > 0.0 or _land.bank_at(at) > 0.0:
		return false
	for list: Array[Vector3] in [_taken, _avoid]:
		for other in list:
			if Vector2(at.x - other.x, at.z - other.y).length() < room + other.z:
				return false
	for i in 8:
		var out := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * (room + 1.5)
		if (
			_land.is_groomed(at + out)
			or absf(_land.height_at(at.x + out.x, at.z + out.z) - at.y) > 1.3
		):
			return false
	return not _is_at_station(at, room) and not _is_under_cable(at, room)


## Terraces, their stairs, and the room in front of them where people come and go.
func _is_at_station(at: Vector3, room: float) -> bool:
	for deck in _land.decks:
		var p := (at - deck.centre).rotated(Vector3.UP, -deck.yaw)
		if deck.is_bridge:
			if absf(p.x) < 4.0 + room and absf(p.z) < deck.half.y + 8.0:
				return true
		elif deck.half.x > 6.0:
			# Where lifts offer a ride, their button would come first.
			if p.length() < Lift.WELCOME + 9.0:
				return true
			var right := deck.half.x + 15.0 + room
			if (
				p.x > -deck.half.x - 2.0 - room
				and p.x < right
				and absf(p.z) < deck.half.y + 2.0 + room
			):
				return true
	return false


func _is_under_cable(at: Vector3, room: float) -> bool:
	var here := Vector2(at.x, at.z)
	for lift: Dictionary in Land.places.lifts:
		for i in lift.supports.size() - 1:
			var a := Land.vec(lift.supports[i].p)
			var b := Land.vec(lift.supports[i + 1].p)
			var close := Geometry2D.get_closest_point_to_segment(
				here, Vector2(a.x, a.z), Vector2(b.x, b.z)
			)
			if close.distance_to(here) < 7.0 + room:
				return true
	return false


# --- Seats ---------------------------------------------------------------------------------------


## Room for one more on every bench: others sit in the middle, so the player sits at the end.
func _add_seats(seats: Array[Transform3D]) -> void:
	for i in seats.size():
		var seat := seats[i]
		var is_table := false
		for j: int in [i - 1, i + 1]:
			if j >= 0 and j < seats.size():
				var other := seats[j]
				var faces := other.basis.z.dot(seat.basis.z) < -0.9
				is_table = is_table or (faces and other.origin.distance_to(seat.origin) < 2.4)
		var beside := seat * Vector3(-0.88 if is_table else 0.66, 0.0, -0.50)
		var kind := Pastime.Kind.TABLE if is_table else Pastime.Kind.BENCH
		var place := Transform3D(seat.basis.orthonormalized(), beside)
		var end := seat * Vector3(-1.75 if is_table else 0.66, 0.0, 0.0 if is_table else -0.50)
		_offer_seat(kind, place, end, seat * Vector3(1.6, 0.0, 0.4))


## place: where the body belongs. stand: where to stand before and after. around: the way past the
## end of it, for those who come from behind.
func _offer_seat(kind: Pastime.Kind, place: Transform3D, stand: Vector3, around: Vector3) -> void:
	var rider := things.rider
	var sit := func() -> void:
		var path: Array[Vector3] = []
		if _is_behind(place, rider):
			path.append(around)
		path.append(stand)
		rider.pastime.begin(rider, kind, place, path)
	things.add(Thing.new("sit", stand, "Sit", sit))


func _is_behind(place: Transform3D, rider: Rider) -> bool:
	return (place.affine_inverse() * rider.position).z > 0.45


# --- Hot chocolate -------------------------------------------------------------------------------


func _add_stall(id: String) -> void:
	var pad: Array = Land.places.pads[id]
	var middle := Land.vec(pad)
	var at := _find(middle, minf(pad[3] * 0.4, 22.0), pad[3] + 62.0, 3.0)
	if at == Vector3.INF:
		return
	# The counter faces the place everybody comes from.
	var out := at - middle
	var place := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at)
	var stall := Kit.put(self, "cocoa_stall")
	stall.transform = place
	stall.visibility_range_end = 420.0
	for x: float in [-0.8, 0.0, 0.8]:
		_land.add_solid(place * Vector3(x, 0.0, 0.1), 0.75, at.y + 2.6)
	var bulbs: Array[Transform3D] = []
	for x: float in [-1.0, 0.0, 1.0]:
		bulbs.append(Transform3D(Basis.IDENTITY, place * Vector3(x, 2.3, -1.0)))
	Soft.many(self, bulbs, Soft.look(Soft.GLOW, Color(1.0, 0.70, 0.32, 0.8)), 320.0)
	var stand := place * Transform3D(Basis(Vector3.UP, PI), Vector3(0.45, 0.0, -1.28))
	var rider := things.rider
	var take := func() -> void:
		rider.pastime.begin(rider, Pastime.Kind.TAKE, stand, [stand.origin] as Array[Vector3])
	var mug := Thing.new("cocoa", stand.origin, "Hot chocolate", take)
	mug.reach = 3.0
	mug.rank = 1
	mug.can = func() -> bool: return not rider.pastime.has_mug
	things.add(mug)
	_add_chairs(at, middle)


## Three deck chairs side by side, close to the stall.
func _add_chairs(near: Vector3, pad: Vector3) -> void:
	var middle := _find(near, 5.5, 34.0, 2.7)
	if middle == Vector3.INF:
		return
	var turn := _to_the_view(middle, pad)
	var chairs: Array[Transform3D] = []
	for i in 3:
		var at := middle + turn * Vector3((i - 1) * 1.75, 0.0, absf(i - 1.0) * 0.12)
		at.y = _land.height_at(at.x, at.z)
		var chair := Transform3D(turn * Basis(Vector3.UP, (1 - i) * 0.07), at)
		chairs.append(chair)
		_offer_seat(
			Pastime.Kind.CHAIR,
			chair,
			chair * Vector3(0.88, 0.0, -0.25),
			chair * Vector3(0.88, 0.0, 1.0)
		)
	Kit.scatter(self, "deck_chair", chairs, 260.0, CLOTHS)
	# Small enough to get up between two of them; walkers go around.
	for chair in chairs:
		_land.add_solid(chair * Vector3(0.0, 0.0, 0.1), 0.42, middle.y + 1.0)


# --- The bell on the summit ----------------------------------------------------------------------


func _add_bell() -> void:
	var top := Vector3(0.0, -INF, 0.0)
	for flag: Dictionary in Land.places.flags:
		var here := Land.vec(flag.p)
		if here.y > top.y:
			top = here
	var at := _find(top, 4.5, 16.0, 1.9, 0.90)
	if at == Vector3.INF:
		return
	var out := at - top
	var place := Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), at)
	Kit.put(self, "bell_frame").transform = place
	bell = Kit.put(self, "bell")
	_clapper = Kit.put(self, "clapper")
	_rope = Kit.put(self, "bell_rope")
	for part: MeshInstance3D in [bell, _clapper, _rope]:
		part.transform = place.translated_local(Vector3.UP * PIVOT)
		part.visibility_range_end = 300.0
	for x: float in [-1.15, 1.15]:
		_land.add_solid(place * Vector3(x, 0.0, 0.0), 0.55, at.y + 3.6)
	var stand := place.translated_local(Vector3(0.0, 0.0, 0.52))
	stand.origin.y = _land.height_at(stand.origin.x, stand.origin.z)
	var rider := things.rider
	var ring := func() -> void:
		var path: Array[Vector3] = []
		if (place.affine_inverse() * rider.position).z < 0.3:
			path.append(place * Vector3(2.4, 0.0, 0.4))
		path.append(stand.origin)
		rider.pastime.begin(rider, Pastime.Kind.BELL, stand, path)
	var thing := Thing.new("ring", stand.origin, "Ring the bell", ring)
	thing.reach = 4.0
	thing.rank = 1
	things.add(thing)
	_swinging = 0.02  # a breath of wind, and everything hangs in its place
	things.body.pastimes.rope = _hand_on_rope


## Where the hands hold the rope: 0 as it hangs, 1 pulled all the way down.
func _hand_on_rope(pull: float) -> Vector3:
	return bell.position + Vector3.DOWN * (CLAPPER + GRIP + 0.45 * pull)


## The bell is a pendulum. The clapper hangs in it, and strikes where the bell turns back.
func _ring(delta: float) -> void:
	if _clapper == null:
		return
	var rider := things.rider
	var pull := 0.0
	var is_mine := rider.state == Rider.State.PASTIME and rider.pastime.kind == Pastime.Kind.BELL
	if is_mine:
		pull = things.body.pastimes.pull()
	elif absf(_swing) + absf(_swinging) < 0.002:
		return
	delta = minf(delta, 0.04)
	var before := _swinging
	_swinging += (-9.5 * sin(_swing) + pull * 7.5) * delta
	_swinging *= exp(-0.30 * delta)
	_swing += _swinging * delta
	if before * _swinging < 0.0 and absf(_swing) > 0.16:
		var loud := clampf(absf(_swing) * 1.5, 0.15, 1.0)
		Soundscape.hit("summit_bell", bell.global_position, loud)
		_side = signf(_swing)
	_knocks.x = lerpf(_knocks.x, _swing + _side * 0.30 * minf(absf(_swing) * 4.0, 1.0), 0.2)
	var upright := bell.transform.basis.x.normalized()
	var frame := Basis(upright, Vector3.UP, upright.cross(Vector3.UP).normalized())
	var home := Transform3D(frame, bell.position)
	bell.transform = home * Transform3D(Basis(Vector3.RIGHT, _swing), Vector3.ZERO)
	_clapper.transform = home * Transform3D(Basis(Vector3.RIGHT, _knocks.x), Vector3.ZERO)
	# The rope goes from the clapper to the hands, which stay on one line below the bell.
	var end := _clapper.transform * Vector3(0.0, -CLAPPER, 0.0)
	var down := (_hand_on_rope(pull) - end) / GRIP
	_rope.transform = Transform3D(Basis(frame.x, -down, frame.z), end)
