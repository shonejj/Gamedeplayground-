class_name Weather
extends Node3D
## Sun, sky, haze, drifting clouds, mist in the gorge and falling snow.
##
## The mood changes slowly while you play: colours and strengths are in mood.gd. Each renderer gets
## its own mix. Computers use Godot's full renderer, with light you can see in the air. Phones use
## its mobile renderer. Browsers only have the simple one: see light.gdshaderinc.

const CLOUDS := 64
const SKY := 5000.0  # clouds drift so far to each side
const PUFF := preload("res://mountain/world/cloud.png")
const SOFT := preload("res://mountain/land/air.gdshader")
const SHADOWS := {"forward_plus": 420.0, "mobile": 260.0, "gl_compatibility": 190.0}
const STAY := 75.0  # seconds a mood lasts before the next one begins to show
const CHANGE := 90.0  # seconds until the next one is all there
const STEP := 0.2  # colours move so little that this is often enough
const FLAKES := 620

@export var land: Land

var environment := Environment.new()
var renderer := RenderingServer.get_current_rendering_method()
var mood := Mood.of(Mood.ORDER[0])  # what it is like just now
var sea := CloudSea.new()

var _sun := DirectionalLight3D.new()
var _clouds: MultiMesh
var _homes: Array[Vector4] = []
var _snow: GPUParticles3D
var _mist: Array[FogVolume] = []
var _haze := Haze.new()
var _time := 0.0
var _plumes := Plumes.new()
var _paint := ShaderMaterial.new()  # of the sky
var _look := ShaderMaterial.new()  # of the clouds near the mountains
var _mood := 0  # which one of Mood.ORDER is there or on its way
var _from := mood
var _to := _from
var _since := 0.0
var _due := 0.0
var _is_held := false


func _ready() -> void:
	_haze.land = land
	add_child(_haze)
	_add_sun()
	_add_air()
	_add_clouds()
	_add_snow()
	if renderer == "forward_plus":
		_add_mist()
	sea.land = land
	add_child(sea)
	_plumes.land = land
	add_child(_plumes)
	_apply()


## Changes the weather at once and keeps it, for pictures and tests. "" lets it go on by itself.
func set_mood(id: String) -> void:
	_is_held = id != ""
	if _is_held:
		_mood = Mood.ORDER.find(id)
		_from = Mood.of(id)
		_to = _from
		_since = 0.0
		mood = _from
		_apply()


## The mood that is there or on its way.
func mood_name() -> String:
	return Mood.ORDER[_mood]


func _go_on(delta: float) -> void:
	if not _is_held:
		_since += delta
		if _since > CHANGE + STAY:
			_mood = (_mood + 1) % Mood.ORDER.size()
			_from = _to
			_to = Mood.of(Mood.ORDER[_mood])
			_since = 0.0
	_due -= delta
	if _due <= 0.0:
		_due = STEP
		if _since < CHANGE + 1.0 and _from != _to:
			mood = Mood.mix(_from, _to, smoothstep(0.0, CHANGE, _since))
			_apply()


## Hands the mood to everything that draws.
func _apply() -> void:
	var sun: Color = mood.sun
	var air: Color = mood.air
	_sun.light_color = sun
	_sun.light_energy = mood.sun_much
	# The film curve of the other renderers makes shade lighter.
	var energy: float = mood.air_much * (1.12 if renderer == "gl_compatibility" else 1.0)
	environment.ambient_light_color = air
	environment.ambient_light_energy = energy
	_tell("air_light", _light(air, energy))
	environment.fog_light_color = mood.haze
	environment.fog_height_density = mood.low
	environment.fog_sun_scatter = mood.scatter
	for part: String in ["zenith", "middle", "horizon", "warm", "heaps", "night"]:
		_paint.set_shader_parameter(part, mood[part])
	_paint.set_shader_parameter("cloud_bright", mood.cloud)
	_paint.set_shader_parameter("cloud_dim", mood.cloud_dim)
	_look.set_shader_parameter("bright", mood.cloud)
	_look.set_shader_parameter("dim", mood.cloud_dim)
	sea.much = mood.sea
	sea.paint(mood.cloud.srgb_to_linear(), mood.cloud_dim.srgb_to_linear())
	var high: Color = mood.high
	_tell("high_sun", Vector4(high.r, high.g, high.b, Land.places.pads.crown[1] * 0.45))
	var bright: Color = mood.cloud.srgb_to_linear()
	_tell("daylight", Vector4(bright.r, bright.g, bright.b, mood.shade))
	_tell("evening", mood.evening)
	Wind.strength = mood.wind
	_snow.amount_ratio = clampf(mood.snow, 0.05, 1.0)
	_snow.emitting = mood.snow > 0.03
	_plumes.visible = mood.wind > 0.4
	_mist_around(Vector3.INF)


## The haze gets thick when the camera is inside the clouds.
func _mist_around(eye: Vector3) -> void:
	var deep := 0.0 if eye == Vector3.INF else sea.inside(eye)
	var thick: float = mood.thick + CloudSea.MIST * deep * deep
	if absf(environment.fog_density - thick) < 0.000001 and eye != Vector3.INF:
		return
	environment.fog_density = thick
	environment.fog_sky_affect = lerpf(0.12, 1.0, deep)
	environment.fog_light_color = mood.haze.lerp(mood.cloud, deep * 0.8)
	var haze := _light(environment.fog_light_color, 1.0)
	_tell("haze", Vector4(haze.x, haze.y, haze.z, thick))
	_tell("haze_low", Vector4(environment.fog_height, mood.low, 0.0, 0.0))


func _tell(id: String, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(id, value)


func _light(color: Color, energy: float) -> Vector3:
	var light := color.srgb_to_linear() * energy
	return Vector3(light.r, light.g, light.b)


func _add_sun() -> void:
	_sun.look_at_from_position(Land.vec(Land.places.to_sun), Vector3.ZERO)
	_sun.layers |= WarmUp.LAYER
	_sun.light_angular_distance = 0.6 if renderer == "forward_plus" else 0.0
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if renderer == "gl_compatibility"
		else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	)
	var reach: float = SHADOWS[renderer]
	_sun.directional_shadow_max_distance = reach
	_sun.directional_shadow_split_1 = 0.42 if renderer == "gl_compatibility" else 0.13
	_sun.directional_shadow_split_2 = 0.28
	_sun.directional_shadow_split_3 = 0.55
	_sun.directional_shadow_fade_start = 0.72
	_sun.directional_shadow_blend_splits = renderer != "gl_compatibility"
	_sun.shadow_bias = 0.06
	_sun.shadow_normal_bias = 1.6
	_sun.shadow_blur = 1.2
	_sun.light_volumetric_fog_energy = 1.0
	add_child(_sun)
	set_shadows(1.0)


func _add_air() -> void:
	_paint.shader = preload("res://mountain/land/sky.gdshader")
	_paint.set_shader_parameter("clouds", load("res://mountain/world/clouds.png"))
	var sky := Sky.new()
	sky.sky_material = _paint
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	# Only drawn again when the mood changes, a small part in each picture.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var air := environment
	air.background_mode = Environment.BG_SKY
	air.sky = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_sky_contribution = 0.0
	# Haze: thin up high, thick in the valleys, brighter towards the sun.
	air.fog_enabled = true
	air.fog_height = 210.0
	air.adjustment_enabled = renderer != "gl_compatibility"
	air.adjustment_contrast = 1.05
	air.adjustment_saturation = 1.06
	if renderer == "gl_compatibility":
		air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	else:
		air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		air.tonemap_exposure = 0.98
		air.tonemap_white = 2.0
		air.glow_enabled = true
		air.glow_intensity = 0.35
		air.glow_bloom = 0.02
		air.glow_hdr_threshold = 1.15
		air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if renderer == "forward_plus":
		air.ssao_enabled = true
		air.ssao_radius = 2.6
		air.ssao_intensity = 2.4
		air.ssao_power = 1.4
		air.ssao_detail = 0.6
		air.volumetric_fog_enabled = true
		air.volumetric_fog_density = 0.00035
		air.volumetric_fog_albedo = Color(0.93, 0.96, 1.0)
		air.volumetric_fog_emission = Color(0.55, 0.68, 0.86)
		air.volumetric_fog_emission_energy = 0.0
		air.volumetric_fog_anisotropy = 0.55
		air.volumetric_fog_length = 520.0
		air.volumetric_fog_detail_spread = 1.6
		air.volumetric_fog_ambient_inject = 1.0
		air.volumetric_fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)


## much: 1 for shadows as far as this renderer can afford them, 0 for none.
func set_shadows(much: float) -> void:
	var on := much > 0.0
	_sun.shadow_enabled = on
	_sun.directional_shadow_max_distance = SHADOWS[renderer] * maxf(much, 0.1)
	RenderingServer.global_shader_parameter_set("two_passes", 1.0 if on else 0.0)


## How far from the camera things throw a shadow, in metres.
func shadow_reach() -> float:
	return _sun.directional_shadow_max_distance if _sun.shadow_enabled else 0.0


## Light you can see in the air, and shade in small corners. Costs the most of all effects.
func set_rich(on: bool) -> void:
	environment.ssao_enabled = on and renderer == "forward_plus"
	environment.volumetric_fog_enabled = on and renderer == "forward_plus"
	_haze.set_rich(on)


func _process(delta: float) -> void:
	_time += delta
	Wind.blow(delta)
	_go_on(delta)
	_tell("sea", Vector4(sea.top, CloudSea.DEEP, sea.much, _time))
	for i in _homes.size():
		var home := _homes[i]
		var x := wrapf(home.x + _time * (1.5 + home.w * 0.02), -SKY, SKY)
		var fade := clampf((SKY - absf(x)) / 900.0, 0.0, 1.0)
		var size := Vector3(home.w, home.w * 0.55, home.w)
		_clouds.set_instance_transform(
			i, Transform3D(Basis.from_scale(size), Vector3(x, home.y, home.z))
		)
		_clouds.set_instance_color(i, Color(1, 1, 1, fade))
	var camera := get_viewport().get_camera_3d()
	if camera:
		_mist_around(camera.global_position)
		_snow.global_position = (
			camera.global_position - camera.global_basis.z * 34.0 + Vector3.UP * 12.0
		)


func _add_clouds() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var material := _look
	material.shader = SOFT
	material.set_shader_parameter("kind", 3)
	material.set_shader_parameter("puff", PUFF)
	material.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	material.set_shader_parameter("tint", Color(1, 1, 1, 0.62))
	_clouds = MultiMesh.new()
	_clouds.transform_format = MultiMesh.TRANSFORM_3D
	_clouds.use_colors = true
	_clouds.mesh = quad
	_clouds.instance_count = CLOUDS
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for i in CLOUDS:
		# Some fill the valley, others hang around the peaks close by and far away.
		var spot := Vector4(random.randf_range(-SKY, SKY), 0.0, random.randf_range(-4400, SKY), 0.0)
		match i % 4:
			0:
				spot.y = random.randf_range(230, 420)
				spot.w = random.randf_range(130, 280)
				spot.z = random.randf_range(900, SKY)
			1, 2:
				spot.y = random.randf_range(650, 1350)
				spot.w = random.randf_range(170, 420)
			3:
				spot.y = random.randf_range(1350, 2300)
				spot.w = random.randf_range(400, 850)
				spot.z = [-1, 1][random.randi() % 2] * random.randf_range(2900, 6200)
		_homes.append(spot)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _clouds
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-6000, 0, -7000), Vector3(12000, 3600, 14000))
	add_child(node)


## Banks of mist lying in the gorge. The sun shines through them.
func _add_mist() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.022
	noise.fractal_octaves = 4
	var pattern := NoiseTexture3D.new()
	pattern.width = 64
	pattern.height = 32
	pattern.depth = 64
	pattern.seamless = true
	pattern.noise = noise
	for spot: Array in Land.places.mist:
		var bank := FogVolume.new()
		bank.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		bank.size = Vector3(spot[3], spot[4], spot[3])
		bank.position = Land.vec(spot)
		var look := ShaderMaterial.new()
		look.shader = preload("res://mountain/land/mist.gdshader")
		look.set_shader_parameter("pattern", pattern)
		bank.material = look
		add_child(bank)
		_mist.append(bank)


func _add_snow() -> void:
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(46, 24, 40)
	move.direction = Vector3(0.7, -1.0, 0.2)
	move.spread = 14.0
	move.initial_velocity_min = 1.6
	move.initial_velocity_max = 3.4
	move.gravity = Vector3.ZERO
	move.turbulence_enabled = true
	move.turbulence_noise_strength = 0.6
	move.turbulence_noise_scale = 3.0
	move.scale_min = 0.4
	move.scale_max = 1.2
	var flake := QuadMesh.new()
	flake.size = Vector2(0.10, 0.10)
	var look := ShaderMaterial.new()
	look.shader = SOFT
	look.set_shader_parameter("kind", 2)
	look.set_shader_parameter("puff", load("res://mountain/world/flake.png"))
	look.set_shader_parameter("surface_tex", load("res://mountain/world/surface.png"))
	look.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	look.set_shader_parameter("softness", 0.02)
	# Flakes right in front of the camera would be big white discs.
	look.set_shader_parameter("close", Vector2(4.0, 14.0))
	flake.material = look
	move.color = Color(1, 1, 1, 0.75)
	_snow = GPUParticles3D.new()
	_snow.amount = FLAKES
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.process_material = move
	_snow.draw_pass_1 = flake
	_snow.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
	add_child(_snow)
