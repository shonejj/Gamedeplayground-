class_name Soundscape
extends Node3D
## Everything you hear on the mountain. The loops run side by side and only their volumes move,
## driven by how fast you are, how hard the edges dig in and what kind of snow is under them.
## Single sounds come from their place in the world: Soundscape.hit("gate", at).

const FOLDER := "res://mountain/sound/"
const FULL := 34.0  # the speed where everything is at its loudest
const VOICES := 14
const SILENT := 0.002
## Number of versions of each single sound, and how far away it can be heard.
const HITS := {
	"step": [6, 45.0],
	"plank": [5, 55.0],
	"thump": [3, 90.0],
	"tumble": [2, 90.0],
	"shed": [3, 80.0],
	"gate": [3, 90.0],
	"clack": [2, 110.0],
	"door": [1, 60.0],
	"pole": [3, 40.0],
	"grab": [4, 40.0],
	"scuff": [4, 40.0],
	"axe": [4, 70.0],
	"kick": [4, 50.0],
	"pebbles": [2, 70.0],
	"wing_open": [1, 120.0],
	"wing_fold": [1, 80.0],
	"leap": [2, 60.0],
	"stroke": [5, 40.0],
	"puck": [3, 90.0],
	"summit_bell": [1, 1600.0],
	"throw": [2, 40.0],
	"splat": [3, 90.0],
	"mug": [2, 30.0],
	"strap": [2, 40.0],
	"whee": [3, 70.0],
	"clap": [3, 60.0],
	"titmouse": [4, 160.0],
	"chough": [4, 420.0],
	"raven": [2, 420.0],
	"ice_ping": [2, 200.0],
	"snow_slide": [2, 90.0],
	"far_rumble": [1, 700.0],
}
## Loops that stay around you, and those that have a place, with how far they carry.
const AROUND: Array[String] = [
	"glide",
	"powder",
	"carve",
	"scrape",
	"rush",
	"whistle",
	"flutter",
	"wind",
	"forest",
	"blade",
	"rattle",
	"air_summit",
	"air_forest",
	"air_gorge",
	"air_lake",
	"air_cloud"
]
const PLACED := {"motor": 9.0, "village": 34.0, "passing": 4.0}

static var calm := 0.0  ## 1 while somebody rests: wind and woods step back

static var _now: Soundscape

@export var rider: Rider
@export var body: RiderBody
@export var forest: Forest
@export var crowd: Crowd

var level := {}  # loop: how loud it is now, 0 to 1
## How much of each kind of place this is, 0 to 1: it follows the player slowly.
var places := {"summit": 0.0, "forest": 0.0, "gorge": 0.0, "lake": 0.0, "cloud": 0.0}

var _loops := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _streams := {}
var _last := {}
var _ears := AudioListener3D.new()
var _outside: AudioEffectLowPassFilter
var _soft := 0.0  # 0 groomed snow, 1 deep snow
var _ice := 0.0
var _trees := 0.0
var _inside := 0.0  # 1 in a closed cabin
var _filled := 1.0  # falls to 0 when the wing has just opened
var _bird := 4.0
var _odd := 20.0  # seconds until the next single sound of the place
var _weather: Weather
var _random := RandomNumberGenerator.new()


func _enter_tree() -> void:
	_now = self


func _exit_tree() -> void:
	if _now == self:
		_now = null


func _ready() -> void:
	_weather = get_node_or_null("../Weather") as Weather
	for id in AROUND:
		var loop := AudioStreamPlayer.new()
		_add_loop(id, load(FOLDER + id + ".ogg"), loop)
	for id: String in PLACED:
		var loop := AudioStreamPlayer3D.new()
		loop.unit_size = PLACED[id]
		loop.max_distance = PLACED[id] * 12.0
		loop.attenuation_filter_cutoff_hz = 9000.0
		_add_loop(id, load(FOLDER + ("carve" if id == "passing" else id) + ".ogg"), loop)
	for id: String in HITS:
		var made: Array[AudioStream] = []
		for i in int(HITS[id][0]):
			made.append(load(FOLDER + id + ("_%d.wav" % (i + 1) if HITS[id][0] > 1 else ".wav")))
		_streams[id] = made
	if OS.has_feature("web"):
		_hand_over()
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Outside"
		voice.attenuation_filter_cutoff_hz = 7000.0
		add_child(voice)
		_voices.append(voice)
	# You hear what the skier hears, not what the camera far above would.
	add_child(_ears)
	_ears.make_current()
	_outside = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Outside"), 0)
	var pad: Array = Land.places.pads.village
	(_loops.village as Node3D).position = Vector3(pad[0], pad[1] + 3.0, pad[2])
	rider.jumped.connect(_on_jumped)
	rider.landed.connect(_on_landed)
	rider.fell.connect(func(_push: Vector3) -> void: _at_feet("tumble", 0.9))
	rider.bumped.connect(_on_bumped)
	rider.boarded.connect(_on_boarded)
	rider.wing_closed.connect(func() -> void: _at_feet("wing_fold", 0.7))
	rider.wing_opened.connect(_on_wing_opened)
	body.stepped.connect(_on_stepped)
	body.touched.connect(_on_touched)
	body.poled.connect(func() -> void: _at_feet("pole", 0.35))
	body.stroked.connect(func() -> void: _at_feet("stroke", 0.30 + 0.25 * rider.skating.effort))


## The browser plays the sounds by itself. Without this it gets each one when it is first heard, and
## the game stops for a moment.
func _hand_over() -> void:
	for made: Array[AudioStream] in _streams.values():
		for stream in made:
			if not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)


## Play a single sound at a place in the world.
static func hit(id: String, at: Vector3, loud := 1.0) -> void:
	if _now:
		_now._hit(id, at, loud)


func _hit(id: String, at: Vector3, loud: float) -> void:
	var reach: float = HITS[id][1]
	if at.distance_squared_to(_ears.global_position) > reach * reach:
		return
	var made: Array[AudioStream] = _streams[id]
	var pick := _random.randi() % made.size()
	if made.size() > 1 and pick == _last.get(id, -1):
		pick = (pick + 1) % made.size()  # the same one twice in a row sounds like a machine
	_last[id] = pick
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = made[pick]
	voice.position = at
	voice.unit_size = reach * 0.16
	voice.max_distance = reach
	_set_loud(voice, loud * _random.randf_range(0.85, 1.0))
	voice.pitch_scale = _random.randf_range(0.93, 1.08)
	voice.play()


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var here := rider.visible_position + Vector3.UP * 1.6
	_ears.global_transform = Transform3D(camera.global_basis if camera else Basis.IDENTITY, here)
	_feel_the_ground(delta)
	_feel_the_place(delta)
	var goals := _mix()
	for id: String in _loops:
		# Quick to start, slower to fade, so short hops do not chop the sound.
		var goal: float = goals.get(id, 0.0)
		var quick := 14.0 if goal > level[id] else 6.0
		_set_level(id, lerpf(level[id], goal, 1.0 - exp(-quick * delta)))
	_follow_places()
	_call_birds(delta)
	_call_the_place(delta)


func _feel_the_ground(delta: float) -> void:
	var cover := rider.land.cover_at(rider.position.x, rider.position.z)
	var groomed := rider.land.is_groomed(rider.position) or cover.g > 0.5
	var smooth := 1.0 - exp(-7.0 * delta)
	_soft = lerpf(_soft, 0.0 if groomed or cover.b > 0.4 else 1.0, smooth)
	_ice = lerpf(_ice, cover.b, smooth)
	_trees = lerpf(_trees, forest.density_at(rider.position), 1.0 - exp(-1.2 * delta))
	var in_cabin: bool = rider.state == Rider.State.RIDE and rider.lift.plan.kind == "cabin"
	_inside = lerpf(_inside, 1.0 if in_cabin else 0.0, 1.0 - exp(-3.5 * delta))
	_filled = move_toward(_filled, 1.0, delta * 0.45)
	if _outside:
		_outside.cutoff_hz = lerpf(18000.0, 700.0, sqrt(_inside))


## Height, trees, a gorge, ice underfoot and cloud around: each decides how one loop sounds.
func _feel_the_place(delta: float) -> void:
	var at := rider.position
	var goal := {
		"summit": smoothstep(700.0, 1800.0, at.y),
		"forest": _trees,
		"gorge": 1.0 - smoothstep(30.0, 110.0, _from_gorge(at)),
		"lake": 1.0 if rider.land.is_ice(at) else 0.0,
		"cloud": _weather.sea.inside(at) if _weather else 0.0,
	}
	var smooth := 1.0 - exp(-delta / 0.8)
	for id: String in places:
		places[id] = lerpf(places[id], goal[id], smooth)


## Metres along the ground to the nearest hanging bridge: they cross the gorges. Only for who is not
## far above it.
func _from_gorge(at: Vector3) -> float:
	var best := INF
	for bridge: Dictionary in Land.places.bridges:
		var middle := Land.vec(bridge.a).lerp(Land.vec(bridge.b), 0.5)
		if at.y < middle.y + 20.0:
			best = minf(best, Vector2(at.x - middle.x, at.z - middle.z).length())
	return best


func _call_the_place(delta: float) -> void:
	_odd -= delta
	if _odd > 0.0:
		return
	_odd = _random.randf_range(15.0, 60.0)
	var id := ""
	if places.lake > 0.5:
		id = "ice_ping"
	elif places.gorge > 0.5 or places.summit > 0.8:
		id = "far_rumble"
	elif places.forest > 0.25:
		id = "snow_slide"
	elif places.summit > 0.1:
		id = "raven"
	if id == "":
		return
	var turn := _random.randf() * TAU
	var out := Vector3(cos(turn), 0.15, sin(turn)) * _random.randf_range(20.0, 60.0)
	_hit(id, rider.position + out, 0.4)


## How loud every loop should be right now.
func _mix() -> Dictionary:
	var mix := {}
	var speed := rider.speed()
	var fast := clampf(speed / FULL, 0.0, 1.0)
	var open := 1.0 - _inside * 0.45
	if rider.state == Rider.State.SKI and rider.land.deck_at(rider.position) == null:
		var edge := clampf(rider.skid.length() / 6.0, 0.0, 1.0)
		if rider.drifting:
			edge = maxf(edge, 0.8)
		var moving := smoothstep(0.6, 13.0, speed)
		var lean := absf(rider.bank) * smoothstep(4.0, 16.0, speed)
		var firm := 1.0 - _soft
		mix.glide = moving * (0.12 + 0.42 * firm) * (1.0 - edge * 0.5)
		mix.powder = moving * _soft * (0.50 + 0.35 * edge)
		mix.carve = lean * (0.22 + 0.55 * firm) + _ice * moving * 0.35
		mix.scrape = edge * smoothstep(1.5, 11.0, speed) * (0.35 + 0.45 * firm)
		_pitch("glide", 0.80 + 0.45 * fast + 0.15 * _ice)
		_pitch("powder", 0.82 + 0.38 * fast)
		_pitch("carve", 0.82 + 0.40 * fast + 0.18 * _ice)
		_pitch("scrape", 0.85 + 0.30 * fast)
		if rider.gear.kind != Gear.Kind.SKIS:
			_mix_gear(mix, moving, firm, fast)
	elif rider.state == Rider.State.SKATE:
		var spin := clampf(absf(rider.skating.whirl) / Skating.WHIRL, 0.0, 1.0)
		var quick := clampf(speed / Skating.SPRINT, 0.0, 1.0)
		mix.blade = maxf(smoothstep(0.4, 9.0, speed) * 0.42, spin * 0.30) + absf(rider.bank) * 0.16
		if rider.braking:
			mix.scrape = 0.65 * smoothstep(1.0, 7.0, speed)
			_pitch("scrape", 1.25)
		_pitch("blade", 0.80 + 0.35 * quick + 0.30 * spin + 0.10 * absf(rider.bank))
	elif rider.state == Rider.State.FALL:
		mix.scrape = clampf(speed / 9.0, 0.0, 0.5)
	var high := clampf((rider.position.y - 200.0) / 1500.0, 0.0, 1.0)
	mix.wind = (0.13 + 0.30 * high) * (1.0 - _trees * 0.35) * open
	mix.forest = _trees * 0.34 * open
	mix.air_summit = places.summit * 0.34 * open
	mix.air_forest = places.forest * 0.30 * open
	mix.air_gorge = places.gorge * 0.36 * open
	mix.air_lake = places.lake * 0.36 * open
	mix.air_cloud = places.cloud * 0.42
	mix.wind *= 1.0 - 0.5 * maxf(places.lake, maxf(places.gorge, places.cloud))
	mix.rush = fast * fast * 0.75
	if rider.state == Rider.State.RIDE:
		mix.rush = 0.10 + 0.25 * fast  # the air around the cabin, and the cable it hangs on
	if rider.state == Rider.State.AIR:
		mix.rush = maxf(mix.rush, clampf(speed / 26.0, 0.0, 1.0) * 0.45)
	if rider.state == Rider.State.GLIDE:
		var diving := smoothstep(Flight.CALM + 1.0, Flight.DIVE - 5.0, speed)
		mix.rush = 0.24 + 0.46 * diving
		mix.whistle = 0.045 + 0.16 * diving + 0.05 * absf(rider.bank)
		mix.flutter = 0.16 + 0.30 * diving + 0.55 * (1.0 - _filled) + 0.12 * absf(rider.bank)
		_pitch("whistle", 0.92 + 0.35 * diving)
		_pitch("flutter", 0.90 + 0.45 * diving)
	for id: String in ["wind", "forest", "air_summit", "air_forest", "air_gorge", "air_lake"]:
		mix[id] *= 1.0 - 0.45 * calm
	mix.village = 0.22 * open
	mix.motor = 0.34 * open
	mix.passing = 0.30
	return mix


## One wide board sounds deeper than two skis. A sledge hisses and rattles.
func _mix_gear(mix: Dictionary, moving: float, firm: float, fast: float) -> void:
	if rider.gear.kind == Gear.Kind.SLEDGE:
		mix.rattle = moving * (0.22 + 0.36 * firm)
		mix.glide *= 0.35
		mix.carve *= 0.25
		if rider.braking:
			mix.scrape = moving * 0.6
		_pitch("rattle", 0.80 + 0.45 * fast)
		return
	var deep := 0.86 if rider.gear.kind == Gear.Kind.BOARD else 0.72
	if rider.gear.kind == Gear.Kind.SURFER:
		mix.powder = minf(mix.powder * 1.35, 1.0)
	for id: String in ["glide", "powder", "carve", "scrape"]:
		_loops[id].pitch_scale *= deep


## Lift motors and passing skiers: one player each, moved to whoever is nearest.
func _follow_places() -> void:
	var here := rider.visible_position
	var best := Vector3.INF
	for pad: String in ["base", "midway", "highdeck", "pine_base", "pine_top"]:
		var at := Land.vec(Land.places.pads[pad]) + Vector3.UP * 6.0
		if at.distance_squared_to(here) < best.distance_squared_to(here):
			best = at
	(_loops.motor as Node3D).position = best
	(_loops.passing as Node3D).position = crowd.nearest


func _call_birds(delta: float) -> void:
	_bird -= delta
	if _bird > 0.0:
		return
	_bird = _random.randf_range(7.0, 22.0)
	var turn := _random.randf() * TAU
	var out := Vector3(cos(turn), 0.0, sin(turn))
	if _trees > 0.25:
		var at := rider.position + out * _random.randf_range(18.0, 60.0) + Vector3.UP * 9.0
		_hit("titmouse", at, 0.30)
	elif rider.position.y > 650.0:
		var at := rider.position + out * _random.randf_range(60.0, 190.0) + Vector3.UP * 60.0
		_hit("chough", at, 0.45)


func _at_feet(id: String, loud: float) -> void:
	_hit(id, rider.position, loud)


func _on_jumped() -> void:
	_at_feet("leap", 0.55)
	if rider.gear.kind == Gear.Kind.SLEDGE and not rider.on_skates and rider.speed() > 6.0:
		_at_feet("whee", 0.32)


func _on_landed(hard: float) -> void:
	var on_wood := rider.land.deck_at(rider.position) != null
	if on_wood or hard < 2.5:
		_at_feet("plank" if on_wood else "step", 0.8)
	else:
		_at_feet("thump", clampf(0.15 + hard * 0.045, 0.0, 0.8))


func _on_bumped() -> void:
	_at_feet("thump", 0.7)
	_hit("shed", rider.position + Vector3.UP * 5.0, 0.8)


func _on_boarded() -> void:
	_at_feet("door" if rider.lift.plan.kind == "cabin" else "plank", 0.8)


func _on_wing_opened() -> void:
	_filled = 0.0
	_at_feet("wing_open", 0.8)


func _on_stepped(at: Vector3) -> void:
	var loud := 0.16 + 0.16 * clampf(rider.speed() / Afoot.RUN_SPEED, 0.0, 1.0)
	_hit("plank" if rider.land.deck_at(at + Vector3.UP * 0.3) else "step", at, loud)


## Hands and feet on a wall.
func _on_touched(at: Vector3, is_hand: bool, is_ice: bool) -> void:
	if is_ice:
		_hit("axe" if is_hand else "kick", at, 0.34 if is_hand else 0.24)
	elif rider.land.cover_at(at.x, at.z).r < 0.4:
		_hit("step", at, 0.18)
	else:
		_hit("grab" if is_hand else "scuff", at, 0.24 if is_hand else 0.18)
		if not is_hand and _random.randf() < 0.05:
			_hit("pebbles", at, 0.35)


func _pitch(id: String, pitch: float) -> void:
	_loops[id].pitch_scale = pitch


func _add_loop(id: String, stream: AudioStream, loop: Node) -> void:
	loop.stream = stream
	loop.bus = &"Outside"
	loop.volume_linear = 0.0
	add_child(loop)
	# Start somewhere in the middle, so that it does not begin the same way every time.
	loop.play(_random.randf() * stream.get_length())
	loop.stream_paused = true
	_loops[id] = loop
	level[id] = 0.0


## Silent loops are paused: nothing is decoded for them.
func _set_level(id: String, loud: float) -> void:
	level[id] = loud
	var loop: Node = _loops[id]
	loop.stream_paused = loud < SILENT
	if loop is AudioStreamPlayer3D:
		_set_loud(loop, loud)
	else:
		loop.volume_linear = loud


## Sounds in the world get louder without end as you come close, so their own volume is the limit.
func _set_loud(voice: AudioStreamPlayer3D, loud: float) -> void:
	voice.volume_linear = loud
	voice.max_db = linear_to_db(maxf(loud, SILENT))
