class_name Idlers
extends Node3D
## People standing around, chatting and sitting. The graphics card moves them by itself. Only those
## who have to do with the player become real for a while: they wave, cheer, clap hands, jump out of
## the way, stumble or fall, and then go on with what they did.

signal knocked(at: Vector3, push: Vector3)

const SQUARE := 48.0  # people are drawn together in squares of this size
const FAR := 700.0
const REACH := 8.0  # size of the squares used to look who is close
const BODY := 0.95
const GREETS := 6.5  # metres from which people wave
const AGAIN := 70.0  # seconds before the same person waves again
const FANS := 8  # so many cheer at the same time
const LEAPS := 4.4  # metres per second they jump aside with
## What people in boots do instead of skiers.
const IN_BOOTS := {"tumble": "trip", "rise": "to_feet", "wobble": "stagger", "wave": "hello"}
const ONCE: Array[String] = ["tumble", "rise", "wobble", "dodge"]
## Those who can come closer and clap hands.
const FREE: Array[String] = ["stand", "talk", "chat"]

var land: Land
var rider: Rider
var people: Array[Person] = []
var five: HighFive

var _groups := {}  # by square: the two MultiMeshes, near and far
var _spots := {}  # by small square: who stands there
var _loose: Array[Person] = []
var _throng := Throng.new()
var _quiet := 0.0  # seconds until the next one waves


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
	var home: Transform3D
	var is_playing := false  # part of a small scene
	var greeted := -INF  # by the clock of the crowd
	var is_mirrored := false

	func after_five(is_happy: bool) -> void:
		before = People.live(style)
		act = "cheer" if is_happy else "wave"
		time = 0.0
		greeted = People.clock


func add(place: Transform3D, move: String, phase: float, is_playing := false) -> void:
	var person := Person.new()
	person.i = people.size()
	person.place = place
	person.move = move
	person.phase = phase
	person.home = place
	person.is_playing = is_playing
	people.append(person)


## Whether nobody stands there yet. Only while the world is built.
func is_empty_at(at: Vector3, room: float) -> bool:
	return people.all(
		func(one: Person) -> bool: return one.place.origin.distance_squared_to(at) > room * room
	)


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
		var place := _drawn(person).scaled_local(Vector3.ONE * People.SIZE)
		place.origin -= node.position
		node.multimesh.set_instance_transform(person.slot, place)
		node.multimesh.set_instance_color(person.slot, person.tint)
		node.multimesh.set_instance_custom_data(person.slot, _usual(person))


func _usual(person: Person) -> Color:
	if person.is_playing:
		return People.play(person.move, person.phase, person.style)
	return People.loop(person.move, person.phase, person.style)


## Where somebody is drawn: feet along the ground.
func _drawn(person: Person) -> Transform3D:
	if person.move in ["bench", "board_sit"]:
		return person.place
	var turn := person.place.basis
	if person.act == "dodge" and person.is_mirrored:
		turn.x = -turn.x
	return Transform3D(People.leaning(land, turn, person.place.origin), person.place.origin)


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
	_quiet -= delta
	if rider.can_be_touched():
		_look_around(delta)
	_throng.begin()
	for i in range(_loose.size() - 1, -1, -1):
		var person := _loose[i]
		_carry_on(person, delta)
		if person.is_loose:
			_throng.put(person.i, _drawn(person), _pose(person))
		else:
			_loose.remove_at(i)
	_throng.finish()


## Everybody close to the player: some are bumped into, others get out of the way or say hello.
func _look_around(delta: float) -> void:
	var me := rider.position
	var key := Vector2i(floori(me.x / REACH), floori(me.z / REACH))
	var way := rider.velocity * Vector3(1, 0, 1)
	var asked := rider.is_physics_processing() and Input.is_action_just_pressed("interact")
	var friend: Person
	for dz: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			for person: Person in _spots.get(key + Vector2i(dx, dz), []):
				var out := me - person.place.origin
				if absf(out.y) > 2.0 or person.act in ["tumble", "rise"]:
					continue
				out.y = 0.0
				var when := clampf(out.dot(way) / maxf(way.length_squared(), 0.01), 0.0, delta)
				var nearly := out - way * when
				if nearly.length() < BODY and (person.act != "five" or way.length() > 3.0):
					_touch(person, nearly, BODY - out.length())
					return
				if _is_rushed(person, out, way):
					_jump_aside(person, out, way)
				elif _likes(person, out, asked):
					var nearer := friend == null
					nearer = nearer or _away(person) < _away(friend)
					friend = person if nearer else friend
	if friend:
		_greet(friend, asked)


func _away(person: Person) -> float:
	return person.place.origin.distance_squared_to(rider.position)


func _sees(person: Person, out: Vector3) -> bool:
	return -person.place.basis.z.dot(out) > -0.2 * out.length()


## Whether somebody would like to greet the player now.
func _likes(person: Person, out: Vector3, asked: bool) -> bool:
	if person.is_loose or person.move not in ["stand", "talk", "chat", "ready"]:
		return false
	if asked:
		return out.length() < 3.2
	return (
		_quiet <= 0.0
		and out.length() < GREETS
		and _sees(person, out)
		and People.clock - person.greeted > AGAIN
	)


func _greet(person: Person, asked: bool) -> void:
	_quiet = 2.5
	person.greeted = People.clock
	var is_free := person.move in FREE
	if is_free and five and five.can_begin(asked):
		if asked or five.suits(person.place.origin, Vector3.ZERO, 1.0):
			var now := People.loop_now(person.phase, person.style, person.is_playing)
			_begin(person, "five")
			five.offer(person, person.move, now)
			return
	_begin(person, "wave")


## Is the player about to run somebody over who still has time to see it?
func _is_rushed(person: Person, out: Vector3, way: Vector3) -> bool:
	var quick := way.length()
	if quick < 3.5 or person.act in ["dodge", "five"] or person.move in ["bench", "board_sit"]:
		return false
	var when := out.dot(way) / (quick * quick)
	return when < -0.5 and when > -1.0 and (out - way * when).length() < 1.1 and _sees(person, out)


func _jump_aside(person: Person, out: Vector3, way: Vector3) -> void:
	var right := way.normalized().cross(Vector3.UP)
	# To the side they stand on already, if nobody else is there.
	if out.dot(right) > 0.0:
		right = -right
	if not _has_room(person, right) and _has_room(person, -right):
		right = -right
	_begin(person, "dodge")
	person.slide = right * LEAPS
	person.place.basis = Basis.looking_at(-way.normalized())
	person.is_mirrored = person.place.basis.x.dot(right) < 0.0


func _has_room(person: Person, side: Vector3) -> bool:
	var there := person.place.origin + side * 1.4
	if land.touching(there, 0.5) != Vector4.ZERO:
		return false
	for other: Person in _spots.get(Vector2i(floori(there.x / REACH), floori(there.z / REACH)), []):
		if other != person and other.place.origin.distance_to(there) < BODY:
			return false
	return true


## Something great happened there: people around clap and cheer. much: 0 to 1.
func cheer(at: Vector3, much: float) -> int:
	var fans := 0
	var middle := Vector2i(floori(at.x / REACH), floori(at.z / REACH))
	for dz: int in [0, -1, 1, -2, 2, -3, 3]:
		for dx: int in [0, -1, 1, -2, 2, -3, 3]:
			for person: Person in _spots.get(middle + Vector2i(dx, dz), []):
				if fans >= FANS or person.is_loose:
					continue
				if person.move in ["bench", "board_sit", "ready"]:
					continue
				_begin(person, "cheer" if fans % 3 != 1 and much > 0.4 else "applaud")
				person.time = -0.15 - 0.09 * fans  # nobody is as quick as the others
				fans += 1
	return fans


## The nearest person who can stand up and come, or null.
func nearest_friendly(at: Vector3, reach: float) -> Person:
	var best: Person
	var least := reach * reach
	var middle := Vector2i(floori(at.x / REACH), floori(at.z / REACH))
	for dz: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			for person: Person in _spots.get(middle + Vector2i(dx, dz), []):
				var away := person.place.origin.distance_squared_to(at)
				if away < least and person.move in FREE and not person.is_loose:
					least = away
					best = person
	return best


func _touch(person: Person, out: Vector3, deep: float) -> void:
	var away := out.normalized() if out.length() > 0.01 else person.place.basis.x
	var hard := maxf(-rider.velocity.dot(away), 0.0)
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
		elif not person.is_loose:
			_begin(person, "stand")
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
	if not person.is_loose:
		_loosen(person)


## How somebody is right now.
func _pose(person: Person) -> Color:
	if person.act == "" or person.act == "back":
		var usual := _settled(person)
		if person.act == "back" and person.time < Skier.FADE:
			return People.between(person.before, usual, person.time / Skier.FADE)
		return usual
	if person.act == "five":
		return five.pose()
	if person.time < 0.0:
		return person.before
	var move: String = person.act
	if person.move != "ready":
		move = IN_BOOTS.get(move, move)
	var long: float = People.MOVES[move][1]
	var now: Color
	if person.act in ONCE:
		now = People.moment_once(move, person.time / long, person.style)
	else:
		now = People.moment(move, person.time / (long if long > 0.0 else 2.0), person.style)
	if person.time < Skier.FADE:
		return People.between(person.before, now, person.time / Skier.FADE)
	return now


## The same moment that the graphics card shows of somebody it moves by itself.
func _settled(person: Person) -> Color:
	var t := People.loop_now(person.phase, person.style, person.is_playing)
	return People.moment(person.move, t, person.style)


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
	if person.act == "five":
		if not five.is_with(person):
			_begin(person, "wave")
		return
	var long := 1.2 if person.act == "back" else maxf(People.MOVES[person.act][1], 1.2)
	match person.act:
		"tumble":
			if person.time > long + 0.4:
				_begin(person, "rise")
				person.before = Color()
		"rise":
			if person.time > long:
				_begin(person, "wave")
		"wobble", "dodge":
			if person.time > long:
				_begin(person, "stand")
		"back":
			if person.time > Skier.FADE:
				_settle(person)
		_:
			var is_clear := rider.position.distance_to(person.place.origin) > 3.0
			if person.time > 1.7 and (is_clear or person.act != "stand"):
				_go_back(person)


## Back to what they did before. Whoever was pushed away from it just stands there from now on.
func _go_back(person: Person) -> void:
	var is_away := person.place.origin.distance_to(person.home.origin) > 0.25
	is_away = is_away or person.place.basis.z.dot(person.home.basis.z) < 0.9
	if is_away:
		person.move = "ready" if person.move == "ready" else "stand"
		person.is_playing = false
		person.home = person.place
	_begin(person, "back")
