class_name Powder
extends Node3D
## Snow in the air around the rider: clouds and grains thrown up by the edges, bursts when landing,
## snow shaken from trees, wisps that the wind drives over the ground, and air curling off the
## wing tips. Also the soft shadow under a flying rider.

const FLAKE := preload("res://mountain/world/flake.png")
const CLOUD := preload("res://mountain/world/cloud.png")
const SHADE := Color(0.20, 0.32, 0.55)

@export var rider: Rider
@export var body: RiderBody

var _clouds: GPUParticles3D
var _grains: GPUParticles3D
var _burst: GPUParticles3D
var _chunks: GPUParticles3D
var _shed: GPUParticles3D
var _drift: GPUParticles3D
var _shade: MeshInstance3D
var _tips: Array[Trail3D] = []
var _rich := RenderingServer.get_current_rendering_method() == "forward_plus"


func _ready() -> void:
	var many := 1.0 if _rich else 0.5
	_clouds = _make(int(220 * many), 1.9, 1.5, CLOUD, {"spread": 24.0, "rise": 0.5, "calm": 2.6})
	_shape(_clouds, 0.35, 1.0, 0.85, 0.6)
	_grains = _make(int(420 * many), 0.9, 0.075, FLAKE, {"spread": 26.0, "fall": 9.8, "calm": 0.4})
	_shape(_grains, 1.0, 1.0, 0.95, 0.35)
	_burst = _make(int(70 * many), 1.9, 1.5, CLOUD, {"spread": 80.0, "rise": 0.4, "calm": 3.4})
	_shape(_burst, 0.35, 1.0, 0.85, 0.7)
	_chunks = _make(int(120 * many), 1.0, 0.09, FLAKE, {"spread": 62.0, "fall": 9.8, "calm": 0.3})
	_shape(_chunks, 1.0, 1.0, 1.0, 0.2)
	_shed = _make(int(90 * many), 2.2, 0.75, CLOUD, {"spread": 40.0, "fall": 3.2, "calm": 0.7})
	_shape(_shed, 0.4, 1.0, 0.50, 0.7)
	_shed.explosiveness = 0.55
	for once: GPUParticles3D in [_burst, _chunks, _shed]:
		once.one_shot = true
		if once != _shed:
			once.explosiveness = 0.94
	_drift = _make(int(26 * many), 3.6, 3.4, CLOUD, {"spread": 8.0, "fall": 0.0, "calm": 0.0})
	_shape(_drift, 0.7, 1.0, 0.13, 0.0)
	_drift.visibility_aabb = AABB(Vector3.ONE * -80.0, Vector3.ONE * 160.0)
	(_drift.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter(
		"stretch", 1.6
	)
	var blow: ParticleProcessMaterial = _drift.process_material
	blow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	blow.emission_box_extents = Vector3(30.0, 0.4, 30.0)
	blow.angle_min = -14.0
	blow.angle_max = 14.0
	blow.initial_velocity_min = 5.0
	blow.initial_velocity_max = 10.0
	rider.landed.connect(_on_landed)
	rider.fell.connect(func(_push: Vector3) -> void: _throw(9.0))
	rider.bumped.connect(_on_bumped)
	body.touched.connect(_on_touched)
	_add_shade()
	_add_tips()


func _process(_delta: float) -> void:
	var speed := rider.speed()
	var on_skis := rider.state == Rider.State.SKI and rider.land.deck_at(rider.position) == null
	var falling := rider.state == Rider.State.FALL and speed > 2.0
	var way := rider.velocity / maxf(speed, 0.1)
	var skid := rider.skid if on_skis or rider.on_skates else Vector3.ZERO
	var soft := 0.75 if rider.land.is_groomed(rider.position) else 1.0
	var edge := clampf(skid.length() / 6.0, 0.0, 1.0) + (0.5 if rider.drifting else 0.0)
	var much := smoothstep(3.0, 14.0, speed) * soft * (0.55 + edge * 1.3) if on_skis else 0.0
	much *= _by_gear(speed)
	if falling:
		much = 0.9
		edge = 0.6
	var on_ice := rider.state == Rider.State.SKATE
	if on_ice:
		# Shaved ice: hardly anything until the blades are set across.
		edge = clampf(skid.length() / 7.0, 0.0, 1.0)
		much = (0.9 * edge if rider.braking else 0.25 * edge) + 0.12 * rider.skating.effort
	_feed(_clouds, 0.13 * edge * float(rider.braking) if on_ice else much)
	_feed(_grains, much * (0.4 + edge))
	if much > 0.0:
		# The edges push snow outwards, the speed carries it along, the air stops it.
		var out := skid.limit_length(9.0) * 0.55 + Vector3.UP * (1.2 + speed * 0.07 + edge * 1.5)
		var at := rider.visible_position - rider.forward() * 0.35 + rider.up * 0.3
		if rider.gear.is_sideways() and on_skis:
			# All of it comes off the one edge that cuts, right behind the rear foot.
			at += body.basis.x * signf(rider.bank) * 0.25 - rider.forward() * 0.25
			out += body.basis.x * -rider.bank * (2.0 + speed * 0.10) * rider.gear.spray
		_aim(_clouds, at, out + way * speed * 0.22)
		_aim(_grains, at, out * 1.25 + way * speed * 0.35)

	var flying := rider.state == Rider.State.AIR or rider.state == Rider.State.GLIDE
	_shade.visible = flying and rider.height > 0.6 and rider.height < 60.0
	if _shade.visible:
		_place_shade()
	_blow()
	var is_gliding := rider.state == Rider.State.GLIDE and body.wing_open > 0.95
	for i in _tips.size():
		_tips[i].emitting = is_gliding and speed > 7.0
		_tips[i].global_position = body.wing.global_transform * Vector3(i * 10.4 - 5.2, 5.1, 1.2)


## A sledge throws little, unless the heels dig in. A powder surfer in deep snow draws a wave.
func _by_gear(speed: float) -> float:
	var gear := rider.gear
	if gear.kind == Gear.Kind.SLEDGE and rider.braking:
		return 1.8
	var turns := absf(rider.bank) * smoothstep(7.0, 16.0, speed)
	return gear.spray if gear.kind == Gear.Kind.SKIS else gear.spray * (0.7 + 0.9 * turns)


func _feed(snow: GPUParticles3D, much: float) -> void:
	snow.emitting = much > 0.02
	snow.amount_ratio = clampf(much, 0.05, 1.0)


func _aim(snow: GPUParticles3D, at: Vector3, push: Vector3) -> void:
	snow.position = at
	var move: ParticleProcessMaterial = snow.process_material
	move.direction = push.normalized()
	move.initial_velocity_min = push.length() * 0.45
	move.initial_velocity_max = push.length() * 1.25


func _on_landed(hard: float) -> void:
	var ascent := rider.afoot.ascent
	if ascent.mode == Ascent.Mode.WALL and not ascent.is_icy:
		return  # bare rock
	if hard > 2.5 and rider.land.deck_at(rider.position) == null:
		_throw(hard)


func _on_bumped() -> void:
	_throw(4.0)
	_shed.position = rider.position + Vector3.UP * 5.5
	_shed.restart()


## An axe goes into the ice.
func _on_touched(at: Vector3, is_hand: bool, is_ice: bool) -> void:
	if is_hand and is_ice:
		_aim(_chunks, at, rider.afoot.ascent.out * 1.6 + Vector3.UP * 0.8)
		_chunks.amount_ratio = 0.2
		_chunks.restart()


## Somebody else went down in the snow.
func puff(at: Vector3, push: Vector3) -> void:
	if at.distance_to(rider.position) > 60.0 or rider.land.deck_at(at + Vector3.UP) != null:
		return
	for snow: GPUParticles3D in [_burst, _chunks]:
		_aim(snow, at + Vector3.UP * 0.3, push * 0.4 + Vector3.UP * 3.6)
		snow.amount_ratio = 0.8
		snow.restart()


## A little snow falls off two gloves that clap together.
func dust(at: Vector3) -> void:
	_aim(_burst, at, Vector3.UP * 0.8)
	_burst.amount_ratio = 0.12
	_burst.restart()


func _throw(hard: float) -> void:
	var on := rider.velocity * 0.28
	for snow: GPUParticles3D in [_burst, _chunks]:
		var push := on + Vector3.UP * (1.8 + hard * 0.35)
		_aim(snow, rider.position + Vector3.UP * 0.2, push)
		snow.amount_ratio = clampf(hard / 9.0, 0.25, 1.0)
		snow.restart()


## Loose snow streams over open ground high up, along the slope.
func _blow() -> void:
	var at := rider.visible_position
	var high := smoothstep(60.0, 260.0, at.y)
	var is_low := rider.height < 25.0
	_drift.emitting = high > 0.1 and is_low
	_drift.amount_ratio = maxf(high * minf(Wind.gust(at) * 1.6, 1.0), 0.05)
	var floor_at := rider.land.height_at(at.x, at.z)
	var up := rider.land.normal_at(at.x, at.z, 14.0)
	_drift.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, up)), Vector3(at.x, floor_at + 0.9, at.z)
	)
	var move: ParticleProcessMaterial = _drift.process_material
	move.direction = Vector3(Wind.WAY.x, 0.02, Wind.WAY.y)


func _place_shade() -> void:
	var at := rider.visible_position
	at.y = rider.land.floor_at(at) + 0.25
	var up := rider.land.normal_at(at.x, at.z, 2.0)
	var size := 1.0 + rider.height * 0.035
	_shade.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * size), at)
	var dark := 0.5 * (1.0 - smoothstep(20.0, 60.0, rider.height))
	var look: ShaderMaterial = (_shade.mesh as QuadMesh).material
	look.set_shader_parameter("tint", Color(SHADE, dark))


func _add_shade() -> void:
	_shade = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.6
	quad.orientation = PlaneMesh.FACE_Y
	var look := ShaderMaterial.new()
	look.shader = Weather.SOFT
	look.set_shader_parameter("puff", FLAKE)
	look.set_shader_parameter("tint", Color(SHADE, 0.5))
	quad.material = look
	_shade.mesh = quad
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)


func _add_tips() -> void:
	var look := ShaderMaterial.new()
	look.shader = Weather.SOFT
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.42))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	for i in 2:
		var tip := Trail3D.new()
		tip.width = 0.16
		tip.lifetime = 2.2
		tip.color_gradient = fade
		tip.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
		tip.material = look
		tip.emitting = false
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tip)
		_tips.append(tip)


## how: spread in degrees, rise or fall (against or with gravity) and calm (how soon air stops it).
func _make(
	amount: int, life: float, size: float, picture: Texture2D, how: Dictionary
) -> GPUParticles3D:
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.45
	move.spread = how.spread
	var fall: float = how.get("fall", 0.0)
	move.gravity = Vector3(0.0, how.get("rise", 0.0) - fall, 0.0)
	move.damping_min = how.calm * 0.7
	move.damping_max = how.calm * 1.4
	move.angle_max = 360.0
	move.angular_velocity_min = -30.0
	move.angular_velocity_max = 30.0
	if _rich and picture == CLOUD:
		move.turbulence_enabled = true
		move.turbulence_noise_strength = 0.9
		move.turbulence_noise_scale = 3.0
		move.turbulence_influence_min = 0.02
		move.turbulence_influence_max = 0.08
	var look := ShaderMaterial.new()
	look.shader = Weather.SOFT
	look.set_shader_parameter("kind", 2)
	look.set_shader_parameter("puff", picture)
	look.set_shader_parameter("surface_tex", load("res://mountain/world/surface.png"))
	look.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	look.set_shader_parameter("softness", clampf(size * 0.16, 0.02, 0.8))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = look
	var snow := GPUParticles3D.new()
	snow.amount = maxi(amount, 4)
	snow.lifetime = life
	snow.process_material = move
	snow.draw_pass_1 = quad
	snow.emitting = false
	snow.randomness = 0.5
	snow.fixed_fps = 60
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.visibility_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	add_child(snow)
	return snow


## Size when new and when gone, how solid it is, and how much of its life it takes to fade in.
func _shape(snow: GPUParticles3D, young: float, old: float, solid: float, uneven: float) -> void:
	var move: ParticleProcessMaterial = snow.process_material
	move.scale_min = 1.0 - uneven
	move.scale_max = 1.0 + uneven
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.add_point(Vector2(0.0, young), 0.0, 2.5)
	grow.curve.add_point(Vector2(1.0, old))
	move.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(1, 1, 1, 0.0))
	fade.gradient.set_color(1, Color(1, 1, 1, 0.0))
	fade.gradient.add_point(0.07, Color(1, 1, 1, solid))
	fade.gradient.add_point(0.45, Color(1, 1, 1, solid * 0.55))
	move.color_ramp = fade
