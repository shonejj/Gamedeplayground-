class_name Cars
extends Node3D
## Draws the cars of a lift with their doors and the people in them. Where they are comes from the
## lift, in every picture anew: nothing here remembers a place, so nothing can jump.

const GAP := {"cabin": 78.0, "chair": 34.0}  # metres between two cars on the cable
const FLOOR := -5.77  # of a cabin, below the cable
const SEAT := -5.16
## Where the feet of somebody who rides along are, seen from the car.
const PLACE := {"cabin": Vector3(0.0, FLOOR, 0.0), "chair": Vector3(0.43, SEAT - 0.76, 0.0)}
const JOINT := Vector3(0.0, SEAT + 0.62, 0.52)  # around which the bar of a chair turns up
const DETAIL := 240.0  # cars further away than this hang still
const GUESTS := 260.0  # and nobody sees who sits in these
const SLIDE := 1.28  # how far a door opens, in metres
const LIFTED := 1.75  # how far a bar opens, in radians
const PAINT: Array[Color] = [Color("c23a2c"), Color("ece5d6"), Color("2f7f86"), Color("e2a63a")]
const MOST_SEATS := 4

var lift: Lift
var count := 0
var apart := 0.0  # seconds between two cars
var mine := Transform3D()  # the player's car, as it was drawn last

var _is_chair := false
var _bodies: MultiMesh
var _doors: MultiMesh
var _guests := Throng.new()
var _is_taken := PackedByteArray()  # by car and seat
var _swings: Array[Spring] = []  # x: nose up, z: to the side
var _still := PackedFloat32Array()  # 0 to 1: how much of its swing a car shows
var _time := 0.0
var _seats: Array[Transform3D] = []


func setup(of: Lift) -> void:
	lift = of
	_is_chair = lift.plan.kind == "chair"
	var fast: float = Track.FAST[lift.plan.kind]
	count = int(lift.track.lap * fast / float(GAP[lift.plan.kind]))
	apart = lift.track.lap / count
	var random := RandomNumberGenerator.new()
	random.seed = hash(lift.plan.name)
	var tints: Array[Color] = []
	for i in count:
		var swing := Spring.new(1.75, 0.035)
		swing.at = Vector3(random.randf_range(-0.02, 0.02), 0.0, random.randf_range(-0.03, 0.03))
		_swings.append(swing)
		tints.append(Crowd.JACKETS[0] if _is_chair else PAINT[i % PAINT.size()])
	_still.resize(count)
	if _is_chair:
		_bodies = _many(["chair"], tints)
		_doors = _many(["chair_bar"], tints)
	else:
		_bodies = _many(["cabin", "cabin_glass"], tints)
		_doors = _many(["cabin_door", "cabin_pane"], tints)
	if _is_chair:
		for i in MOST_SEATS:
			_seats.append(
				Transform3D(Basis.IDENTITY, Vector3(-1.29 + i * 0.86, SEAT - 0.72, -0.02))
			)
	else:
		for side: float in [-1.0, 1.0]:
			for x: float in [-0.48, 0.48]:
				var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
				_seats.append(Transform3D(turn, Vector3(x, FLOOR, side * 1.05)))
	for i in count * MOST_SEATS:
		# Every third chair is empty, and there is always room for the player.
		var seat := i % MOST_SEATS
		var wants := random.randf() < (0.55 if _is_chair else 0.45)
		_is_taken.append(int(wants and (i / MOST_SEATS) % 3 != 0 and (not _is_chair or seat != 2)))
	add_child(_guests)
	_guests.setup(Crowd.tints(count * MOST_SEATS, random), random)


## One group of copies for the parts of a model that do not move against each other.
func _many(parts: Array[String], tints: Array[Color]) -> MultiMesh:
	var mesh := ArrayMesh.new()
	for part in parts:
		var is_glass := part in ["cabin_glass", "cabin_pane"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, Kit.mesh(part).surface_get_arrays(0))
		mesh.surface_set_material(
			mesh.get_surface_count() - 1, Kit.material("glass" if is_glass else "sky")
		)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.use_custom_data = true
	group.mesh = mesh
	group.instance_count = count
	for i in count:
		group.set_instance_color(i, Color.WHITE)
		group.set_instance_custom_data(i, tints[i].srgb_to_linear())
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	# The cars are everywhere along the lift, so ask only for the whole of it.
	node.custom_aabb = _whole()
	add_child(node)
	return group


func _whole() -> AABB:
	var box := AABB(lift.track.at(0.0), Vector3.ZERO)
	for k in 200:
		box = box.expand(lift.track.at(lift.track.lap * k / 200.0))
	return box.grow(9.0)


## Where a car is at the moment that is drawn, and how it hangs.
func place_of(i: int, clock: float) -> Transform3D:
	var track := lift.track
	var when := fposmod(clock + i * apart, track.lap)
	var turn := Basis(Vector3.UP, track.turn_at(when))
	var much := _still[i]
	if much > 0.0:
		var swing := _swings[i].at * much
		turn = turn * Basis(Vector3.RIGHT, swing.x) * Basis(Vector3.BACK, swing.z)
	return Transform3D(turn, track.at(when))


## How far the door stands open, 0 to 1: at the places where people get in and out.
func openness(when: float) -> float:
	var most := 0.0
	var pace := Track.SLOW
	for stop: float in lift.doors:
		var away := absf(wrapf(when - stop, -lift.track.lap * 0.5, lift.track.lap * 0.5)) * pace
		most = maxf(most, 1.0 - smoothstep(3.6, 5.6, away))
	return most


func kick(i: int, push: Vector3) -> void:
	_swings[i].speed += push


func show_all(clock: float, delta: float, eye: Vector3) -> void:
	_time += delta
	_guests.begin()
	var track := lift.track
	for i in count:
		var when := fposmod(clock + i * apart, track.lap)
		var free := track.free_at(when)
		var spot := track.at(when)
		var away := spot.distance_to(eye)
		# Guided by rails in a station, and far away nobody sees it: no swinging there, but it
		# comes and goes little by little.
		var much := free * (1.0 - smoothstep(DETAIL * 0.6, DETAIL, away))
		if i == lift.car:
			much = free
		if much > 0.0:
			_sway(i, when, free, delta)
		_still[i] = much
		var at := place_of(i, clock)
		_bodies.set_instance_transform(i, at)
		if i == lift.car:
			mine = at
		if free < 0.01:
			var open := openness(when)
			if _is_chair:
				var bar := Transform3D(Basis(Vector3.RIGHT, open * LIFTED), JOINT)
				at *= bar * Transform3D(Basis.IDENTITY, -JOINT)
			else:
				# Out of its frame first, then along the side.
				var out := smoothstep(0.0, 0.15, open) * 0.07
				at = at.translated_local(Vector3(out, 0.0, open * SLIDE))
		_doors.set_instance_transform(i, at)
		if away < GUESTS and _guests.level_of(spot + Vector3.UP * SEAT) >= 0:
			_seat_guests(i, place_of(i, clock) if free < 0.01 else at)
	_guests.finish()


func _seat_guests(i: int, at: Transform3D) -> void:
	for seat in MOST_SEATS:
		var k := i * MOST_SEATS + seat
		if _is_taken[k]:
			var t := _time * 0.13 + i * 0.37 + seat * 0.29
			var move := "sit" if _is_chair else "bench"
			_guests.put(k, at * _seats[seat], People.moment(move, t, _guests.style(k)))


## Cars are weights on a rod: they lag behind when the cable speeds up, knock on the wheels of every
## tower and lean in the wind.
func _sway(i: int, when: float, free: float, delta: float) -> void:
	var track := lift.track
	var rate := lift.rate
	var gains := (track.pace_at(minf(when + 0.2, track.lap)) - track.pace_at(when)) / 0.2
	var pulled := lift.rate_change * track.pace_at(when) + gains * rate * rate
	var push := Vector3(clampf(pulled, -8.0, 8.0) * -0.040, 0.0, 0.0)
	push.z += (sin(_time * 0.35 + i * 0.5) + sin(_time * 0.93 + i * 1.3) * 0.6) * 0.035
	var k := track.towers.bsearch(when)
	var towers := track.towers
	# The wheels of a tower hold the rod straight, so cars never swing against it.
	var near := when - towers[k - 1] if k > 0 else INF
	near = minf(near, towers[k] - when if k < towers.size() else INF) * track.pace_at(when)
	var wide := lerpf(0.04, 0.12, smoothstep(5.0, 22.0, near))
	if k > 0 and free > 0.5:
		# A few knocks right behind a tower.
		var past := (when - track.towers[k - 1]) * track.pace_at(when)
		if past < 3.0:
			push += Vector3(0.20, 0.0, 0.09 if i % 2 else -0.09) * minf(rate, 2.5)
			if past < rate * track.pace_at(when) * delta:
				Soundscape.hit("clack", track.at(when), 0.55 if i == lift.car else 0.4)
	_swings[i].step(minf(delta, 0.05), push)
	# Never wider than the room that was kept free for it.
	_swings[i].at = _swings[i].at.clamp(Vector3(-0.16, 0.0, -wide), Vector3(0.16, 0.0, wide))
