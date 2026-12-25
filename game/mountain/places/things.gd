class_name Things
extends Node3D
## Everything the player can do something with. The nearest thing in reach offers itself with one
## button. Where there is nothing, whoever stands still for a moment may rest.

const CELL := 8.0  # size of the squares used to look what is close
const STILL := 1.3  # seconds of standing before rest is offered
const SLOPE := 0.87  # steeper ground is no place to sit
const VIEWS := 16  # directions looked at to find the best view

@export var land: Land
@export var rider: Rider
@export var body: RiderBody
@export var hud: Hud
@export var marks: SnowMarks

var _grid := {}  # square: the things in it
var _still := 0.0
var _gear := MeshInstance3D.new()  # stuck in the snow while its owner rests
var _print := 0.0


func _ready() -> void:
	var corners := CosyCorners.new()
	corners.things = self
	add_child(corners)
	_gear.material_override = Kit.material("things")
	_gear.visible = false
	add_child(_gear)
	rider.pastime.began.connect(_on_began)
	rider.pastime.ended.connect(func() -> void: _gear.visible = false)


func add(thing: Thing) -> void:
	var key := _square(thing.at)
	if key not in _grid:
		_grid[key] = [] as Array[Thing]
	_grid[key].append(thing)


## The nearest thing in reach, or null.
func nearest(at: Vector3) -> Thing:
	var best: Thing = null
	var least := INF
	var middle := _square(at)
	for dz: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			for thing: Thing in _grid.get(middle + Vector2i(dx, dz), []):
				var away := thing.at.distance_to(at)
				if away < thing.reach and away < least and thing.is_open():
					best = thing
					least = away
	return best


func _square(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL), floori(at.z / CELL))


func _physics_process(delta: float) -> void:
	var pastime := rider.pastime
	if rider.state == Rider.State.PASTIME:
		_still = 0.0
		if pastime.can_make_angel():
			hud.offer("angel", "Snow angel", pastime.make_angel)
		_leave_prints(delta)
		return
	if not rider.is_physics_processing() or rider.speed() > 3.5 or not rider.on_snow():
		_still = 0.0
		return
	var thing := nearest(rider.position)
	if thing:
		hud.offer(thing.id, thing.verb, thing.act, thing.rank)
	_still = _still + delta if rider.speed() < 0.4 else 0.0
	# Beginners first learn to walk and to ski.
	if thing == null and _still > STILL and "ski" in Journey.learned and can_rest():
		hud.offer("rest", "Rest", rest, -3)


## Snow, not too steep, and nobody comes racing down here.
func can_rest() -> bool:
	var at := rider.position
	return (
		rider.state in [Rider.State.WALK, Rider.State.SKI]
		and land.deck_at(at) == null
		and not land.is_ice(at)
		and land.normal_at(at.x, at.z, 1.2).y > SLOPE
		and land.touching(at, 0.9).z <= 0.0
	)


## Sit down in the snow right here and look at the best view.
func rest() -> void:
	var way := best_view(land, rider.position, rider.heading)
	var seat := Transform3D(Basis(Vector3.UP, way), rider.position)
	rider.pastime.begin(rider, Pastime.Kind.SNOW, seat, [rider.position] as Array[Vector3])


## Which way to look from here, as a heading: far and down into the valley, and rather not behind.
static func best_view(ground: Land, at: Vector3, heading: float) -> float:
	var best := heading
	var most := -INF
	var eye := at.y + 1.2
	for i in VIEWS:
		var yaw := heading + i * TAU / VIEWS
		var way := Vector2(-sin(yaw), -cos(yaw))
		var horizon := -1.0
		for far: float in [6.0, 14.0, 30.0, 60.0, 120.0, 240.0]:
			var high := ground.height_at(at.x + way.x * far, at.z + way.y * far)
			horizon = maxf(horizon, (high - eye) / far)
		var good := -maxf(horizon, -0.25) + 0.16 * cos(yaw - heading)
		if good > most:
			most = good
			best = yaw
	return wrapf(best, -PI, PI)


func _on_began() -> void:
	var pastime := rider.pastime
	_print = 0.0
	if not pastime.is_rest() or rider.on_skates:
		return
	var looks := rider.gear.looks
	var turn := Basis(Vector3.UP, 0.3)
	_gear.mesh = Kit.mesh("ski_pair")
	if not looks.is_empty():
		_gear.mesh = Kit.mesh(looks[int(Journey.settings.gear_look) % looks.size()])
		if rider.gear.kind != Gear.Kind.SLEDGE:
			turn = turn * Basis(Vector3.RIGHT, 1.42)  # on its tail
	var beside := Vector3(1.70, 0.0, 0.45)  # out of reach of the arms of a snow angel
	if pastime.kind == Pastime.Kind.CHAIR:
		beside = Vector3(-0.85, 0.0, 0.9)
	elif pastime.kind == Pastime.Kind.BENCH:
		beside = Vector3(0.75, 0.0, 1.0)
	var at := pastime.place * beside
	if pastime.kind == Pastime.Kind.TABLE or land.deck_at(at + Vector3.UP * 0.5) != null:
		return
	var up := 0.62 if turn.y.y < 0.9 else 0.0
	_gear.transform = Transform3D(
		pastime.place.basis * turn, Vector3(at.x, land.height_at(at.x, at.z) + up, at.z)
	)
	_gear.visible = true


## Whoever sits or lies in the snow leaves a hollow, and an angel stays for a while.
func _leave_prints(delta: float) -> void:
	var pastime := rider.pastime
	if pastime.kind != Pastime.Kind.SNOW or pastime.leaving >= 0.0 or pastime.time < 0.9:
		return
	_print -= delta
	if _print > 0.0:
		return
	_print = 0.07 if pastime.sweeping > 0.0 and pastime.sweeping < 6.0 else 1.2
	var ahead := rider.forward()
	marks.print_at(rider.position - ahead * 0.25, ahead * 0.28, 0.27, 0.6, 0.5)
	if pastime.lying > 1.5:
		var out := body.global_transform
		for part: Vector3 in [Vector3(0, 0, 0.55), Vector3(0, 0, 0.98)]:
			marks.print_at(out * part, ahead * 0.22, 0.20 if part.z > 0.9 else 0.30, 0.55, 0.4)
	if pastime.sweeping > 0.0:
		var figure := body.figure
		var place := body.frame()
		for i in 2:
			var s := Figure.LEFT if i == 0 else Figure.RIGHT
			for bones: Vector2i in [
				Vector2i(Figure.ARM, Figure.HAND), Vector2i(Figure.THIGH, Figure.FOOT)
			]:
				var a := place * figure.bones[s + bones.x].origin
				var b := place * figure.bones[s + bones.y].origin
				marks.print_at((a + b) * 0.5, (b - a) * 0.5, 0.09, 0.62, 0.25, 0.3)
