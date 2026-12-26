class_name Scenes
extends Node3D
## Small scenes from a day in the snow. Everybody in one plays a part that is baked into the
## crowd's movements (see MovesScenes) and keeps the same time, so nothing has to be worked out for
## them. Only what they throw flies by itself, and only close to the player.

const NEAR := 90.0
const APART := 7.0  # metres between two scenes
const FLIES := 0.07  # the part of People.PLAY that a snowball is in the air
const THROWN := 0.25  # the moment it leaves the hand
const BALL := 0.075
## For each kind who takes part: movement, when it begins, x and z in metres, and where they look,
## as the angle to the left of -z.
const CASTS := {
	"friends": [["chat", 0.0, 0.0, 0.62, 0.0], ["chat", 0.5, 0.0, -0.62, PI]],
	"picture":
	[["shoot", 0.0, 0.0, 2.1, 0.0], ["pose", 0.0, -0.5, -1.6, PI], ["pose", 0.12, 0.6, -1.7, PI]],
	"snowman": [["build", 0.0, 0.0, 1.35, 0.0], ["build", 0.45, -1.35, -0.25, -PI * 0.45]],
	"fight": [["snowball", 0.0, 0.0, 3.4, 0.0], ["snowball", 0.5, 0.0, -3.4, PI]],
	"help": [["helped", 0.0, 0.0, 0.0, 0.0], ["helper", 0.0, 0.0, -1.5, PI]],
}
const KINDS: Array[String] = ["friends", "snowman", "fight", "picture", "help"]

static var _plains := {}

var land: Land
var rider: Rider
var idlers: Idlers

var _next := 0
var _middles: Array[Vector3] = []
var _fights: Array[Transform3D] = []
var _balls: Array[MeshInstance3D] = []
var _cameras: Array[MeshInstance3D] = []


## So many scenes around a place, one of each kind after the other, where there is room.
func put_some(middle: Vector3, reach: float, many: int, random: RandomNumberGenerator) -> void:
	for i in many:
		for k in 60:
			var a := random.randf() * TAU
			var out := Vector3(cos(a), 0.0, sin(a)) * sqrt(random.randf()) * reach
			if put(KINDS[_next % KINDS.size()], middle + out, random.randf() * TAU):
				_next += 1
				break


## Returns whether there was room.
func put(kind: String, at: Vector3, yaw: float) -> bool:
	at.y = land.height_at(at.x, at.z)
	for other in _middles:
		if other.distance_to(at) < APART:
			return false
	var place := Transform3D(Basis(Vector3.UP, yaw), at)
	var spots: Array[Transform3D] = []
	for part: Array in CASTS[kind]:
		var spot := place * Vector3(part[2], 0.0, part[3])
		spot.y = land.height_at(spot.x, spot.z)
		if absf(spot.y - at.y) > 0.25 or not _has_room(spot):
			return false
		spots.append(Transform3D(place.basis * Basis(Vector3.UP, part[4]), spot))
	if not _has_room(at):
		return false
	_middles.append(at)
	for i in spots.size():
		idlers.add(spots[i], CASTS[kind][i][0], CASTS[kind][i][1], true)
	match kind:
		"snowman":
			var man := Kit.put(self, "snowman")
			man.transform = place.scaled_local(Vector3.ONE * 0.68)
			man.visibility_range_end = 400.0
			land.add_solid(at, 0.5, at.y + 1.6)
		"picture":
			_add_camera(spots[0])
		"fight":
			_fights.append(place)
			_balls.append(_add_ball())
	return true


func _has_room(at: Vector3) -> bool:
	return (
		land.normal_at(at.x, at.z, 1.5).y > 0.96
		and land.touching(at, 0.8) == Vector4.ZERO
		and land.ways.is_free(at, 0.6)
		and land.deck_at(at + Vector3.UP * 4.0) == null
		and not land.is_ice(at)
		and idlers.is_empty_at(at, 1.6)
	)


func _add_ball() -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	var round_one := SphereMesh.new()
	round_one.radius = BALL
	round_one.height = BALL * 2.0
	round_one.radial_segments = 8
	round_one.rings = 4
	ball.mesh = round_one
	ball.material_override = _plain(Color(0.93, 0.95, 1.0))
	add_child(ball)
	ball.visible = false
	return ball


## In the hand of who takes the picture, see "shoot".
func _add_camera(who: Transform3D) -> void:
	var camera := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.17, 0.11, 0.07)
	camera.mesh = box
	camera.material_override = _plain(Color(0.07, 0.08, 0.10))
	camera.visibility_range_end = 60.0
	add_child(camera)
	camera.transform = who
	_cameras.append(camera)


static func _plain(colour: Color) -> StandardMaterial3D:
	if colour not in _plains:
		var made := StandardMaterial3D.new()
		made.albedo_color = colour
		made.roughness = 0.8
		_plains[colour] = made
	return _plains[colour]


func _process(_delta: float) -> void:
	var here := rider.position
	var t := fposmod(People.clock / People.PLAY, 0.5)
	var flight := (t - THROWN) / FLIES
	for i in _fights.size():
		var ball := _balls[i]
		var is_flying := flight > 0.0 and flight < 1.0
		ball.visible = is_flying and _fights[i].origin.distance_squared_to(here) < NEAR * NEAR
		if ball.visible:
			var side := 1.0 if fposmod(People.clock / People.PLAY, 1.0) < 0.5 else -1.0
			var way := lerpf(2.8, -3.3, flight) * side
			var high := lerpf(2.0, 1.75, flight) + 2.2 * flight * (1.0 - flight)
			ball.position = _fights[i] * Vector3(0.0, high, way)
