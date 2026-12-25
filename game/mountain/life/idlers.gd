class_name Idlers
extends Node3D
## People standing around, chatting and sitting. The graphics card moves them by itself. Only those
## the player bumps into become real for a while: they stumble or fall, get up, and stand on.

signal knocked(at: Vector3, push: Vector3)

const SQUARE := 48.0  # people are drawn together in squares of this size
const FAR := 700.0
const REACH := 8.0  # size of the squares used to look who is close
const BODY := 0.95

var land: Land
var rider: Rider
var people: Array[Person] = []

var _groups := {}  # by square: the two MultiMeshes, near and far
var _spots := {}  # by small square: who stands there
var _loose: Array[Person] = []
var _throng := Throng.new()


class Person:
	var i: int
	var place: Transform3D
	var move: String
	var phase: float
	var style: int
	var tint: Color
	var group: Vector2i
	var slot: int
	var is_loose := false
	var act := ""
	var time := 0.0
	var slide := Vector3.ZERO
	var before := Color()


func add(place: Transform3D, move: String, phase: float) -> void:
	var person := Person.new()
	person.i = people.size()
	person.place = place
	person.move = move
	person.phase = phase
	people.append(person)


func setup(random: RandomNumberGenerator) -> void:
	var tints := Crowd.tints(people.size(), random)
	add_child(_throng)
	_throng.setup(tints, random)
	var squares := {}
	for person in people:
		person.style = _throng.style(person.i)
		person.tint = tints[person.i].srgb_to_linear()
		var at := person.place.origin
		person.group = Vector2i(floori(at.x / SQUARE), floori(at.z / SQUARE))
		if person.group not in squares:
			squares[person.group] = [] as Array[Person]
		person.slot = squares[person.group].size()
		squares[person.group].append(person)
		_remember(person)
	for square: Vector2i in squares:
		_draw(square, squares[square])
	set_near(Throng.near)


## The good model is used up to this distance.
func set_near(near: float) -> void:
	for pair: Array in _groups.values():
		(pair[0] as MultiMeshInstance3D).visibility_range_end = near
		(pair[1] as MultiMeshInstance3D).visibility_range_begin = near


func _draw(square: Vector2i, members: Array[Person]) -> void:
	var pair: Array[MultiMeshInstance3D] = []
	var middle := Vector3.ZERO
	for person in members:
		middle += person.place.origin / members.size()
	for level in 2:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = People.mesh(level)
		many.instance_count = members.size()
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = People.material(true)
		node.position = middle
		node.visibility_range_end = FAR
		var box := AABB(members[0].place.origin - middle, Vector3.ZERO)
		for person in members:
			box = box.expand(person.place.origin - middle)
		node.custom_aabb = box.grow(3.0)
		add_child(node)
		pair.append(node)
	_groups[square] = pair
	for person in members:
		_settle(person)


## Hand somebody back to the graphics card, standing where they are now.
func _settle(person: Person) -> void:
	person.is_loose = false
	person.act = ""
	for node: MultiMeshInstance3D in _groups[person.group]:
		var place := person.place.scaled_local(Vector3.ONE * People.SIZE)
		place.origin -= node.position
		node.multimesh.set_instance_transform(person.slot, place)
		node.multimesh.set_instance_color(person.slot, person.tint)
		node.multimesh.set_instance_custom_data(
			person.slot, People.loop(person.move, person.phase, person.style)
		)


func _loosen(person: Person) -> void:
	person.is_loose = true
	for node: MultiMeshInstance3D in _groups[person.group]:
		var nowhere := Transform3D(Figure.NOWHERE, person.place.origin - node.position)
		node.multimesh.set_instance_transform(person.slot, nowhere)
	_loose.append(person)


func _remember(person: Person) -> void:
	var at := person.place.origin
	var key := Vector2i(floori(at.x / REACH), floori(at.z / REACH))
	if key not in _spots:
		_spots[key] = [] as Array[Person]
	_spots[key].append(person)


func _forget(person: Person) -> void:
	var at := person.place.origin
	_spots[Vector2i(floori(at.x / REACH), floori(at.z / REACH))].erase(person)


func _process(delta: float) -> void:
	if rider.can_be_touched():
		_look_for_contact(delta)
	_throng.begin()
	for i in range(_loose.size() - 1, -1, -1):
		var person := _loose[i]
		_carry_on(person, delta)
		if person.is_loose:
			_throng.put(person.i, person.place, _pose(person))
		else:
			_loose.remove_at(i)
	_throng.finish()


func _look_for_contact(delta: float) -> void:
	var me := rider.position
	var key := Vector2i(floori(me.x / REACH), floori(me.z / REACH))
	for dz: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			for person: Person in _spots.get(key + Vector2i(dx, dz), []):
				var out := me - person.place.origin
				if absf(out.y) > 2.0 or person.act in ["tumble", "rise"]:
					continue
				out.y = 0.0
				var way := rider.velocity * Vector3(1, 0, 1)
				var when := clampf(out.dot(way) / maxf(way.length_squared(), 0.01), 0.0, delta)
				var nearly := out - way * when
				if nearly.length() < BODY:
					_touch(person, nearly, BODY - out.length())
					return


func _touch(person: Person, out: Vector3, deep: float) -> void:
	var away := out.normalized() if out.length() > 0.01 else person.place.basis.x
	var hard := maxf(-rider.velocity.dot(away), 0.0)
	if not person.is_loose:
		_loosen(person)
		person.act = "stand"
		person.time = 0.0
	if hard > Skier.HARD:
		_begin(person, "tumble")
		person.slide = -away * hard * 0.6
		person.place.basis = Basis.looking_at(-away)
		knocked.emit(person.place.origin, person.slide)
	else:
		# Excuse me! They take a step back.
		person.slide = -away * maxf(hard * 0.5, 1.2)
		if hard > 3.0 and person.act != "wobble":
			_begin(person, "wobble")
	rider.meet(away, 0.0, maxf(deep, 0.0) * 0.5)


## A snowball at this place, flying this way: whoever it hits staggers a step.
func struck(at: Vector3, way: Vector3) -> bool:
	var key := Vector2i(floori(at.x / REACH), floori(at.z / REACH))
	for person: Person in _spots.get(key, []):
		var off := at - person.place.origin
		if off.y < 0.1 or off.y > 2.3 or Vector2(off.x, off.z).length() > 0.55:
			continue
		if not person.is_loose:
			_loosen(person)
			person.act = "stand"
			person.time = 0.0
		if person.act not in ["tumble", "rise"]:
			person.slide = (way * Vector3(1, 0, 1)).normalized() * 0.9
			_begin(person, "wobble")
		return true
	return false


func _begin(person: Person, act: String) -> void:
	person.before = _pose(person)
	person.act = act
	person.time = 0.0


func _pose(person: Person) -> Color:
	var now: Color
	if person.act in ["stand", "wave"]:
		now = People.moment(person.act, person.time * 0.5, person.style)
	else:
		var long: float = People.MOVES[person.act][1]
		now = People.moment_once(person.act, person.time / long, person.style)
	if person.time < Skier.FADE and person.before.r > 0.0:
		return People.between(person.before, now, person.time / Skier.FADE)
	return now


func _carry_on(person: Person, delta: float) -> void:
	person.time += delta
	if person.slide != Vector3.ZERO:
		_forget(person)
		var at := person.place.origin + person.slide * delta
		var deck := land.deck_at(person.place.origin + Vector3.UP * 0.3)
		if deck:
			at = deck.between_rails(at)
			at.y = deck.height(at)
		else:
			at.y = land.height_at(at.x, at.z)
		person.place.origin = at
		_remember(person)
		person.slide = person.slide.move_toward(Vector3.ZERO, 7.0 * delta)
	var long: float = maxf(People.MOVES[person.act][1], 1.2)
	match person.act:
		"tumble":
			if person.time > long + 0.4:
				_begin(person, "rise")
				person.before = Color()
		"rise":
			if person.time > long:
				_begin(person, "wave")
		"wobble":
			if person.time > long:
				_begin(person, "stand")
		_:
			if person.time > 2.0 and rider.position.distance_to(person.place.origin) > 3.0:
				person.move = "stand" if person.move in ["talk", "bench"] else person.move
				_settle(person)
