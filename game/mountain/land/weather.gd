class_name Weather
extends Node3D
## Sun, sky, haze, drifting clouds, mist in the gorge and falling snow.
##
## Each renderer gets its own mix. Computers use Godot's full renderer, with light you can see
## in the air. Phones use its mobile renderer. Browsers only have the simple one: see
## light.gdshaderinc.

const CLOUDS := 64
const SKY := 5000.0  # clouds drift so far to each side
const PUFF := preload("res://mountain/world/cloud.png")
const SOFT := preload("res://mountain/land/air.gdshader")
const SHADOWS := {"forward_plus": 420.0, "mobile": 260.0, "gl_compatibility": 190.0}
const SUN := 1.08
const AIR := Color(0.70, 0.815, 1.0)  # colour of the light from the sky
const AIR_ENERGY := 0.40
const HAZE := Color(0.72, 0.815, 0.925)

@export var land: Land

var environment := Environment.new()
var renderer := RenderingServer.get_current_rendering_method()

var _sun := DirectionalLight3D.new()
var _clouds: MultiMesh
var _homes: Array[Vector4] = []
var _snow: GPUParticles3D
var _mist: Array[FogVolume] = []
var _haze := Haze.new()
var _time := 0.0


func _ready() -> void:
	_haze.land = land
	add_child(_haze)
	_add_sun()
	_add_air()
	_add_clouds()
	_add_snow()
	if renderer == "forward_plus":
		_add_mist()


func _add_sun() -> void:
	_sun.look_at_from_position(Land.vec(Land.places.to_sun), Vector3.ZERO)
	_sun.light_color = Color(1.0, 0.915, 0.795)  # a low afternoon sun
	_sun.light_energy = SUN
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
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://mountain/land/sky.gdshader")
	paint.set_shader_parameter("puff", PUFF)
	var sky := Sky.new()
	sky.sky_material = paint
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY  # drawn once: the light does not change
	var air := environment
	air.background_mode = Environment.BG_SKY
	air.sky = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = AIR
	# The film curve of the other renderers makes shade lighter.
	var energy := AIR_ENERGY * (1.12 if renderer == "gl_compatibility" else 1.0)
	air.ambient_light_energy = energy
	air.ambient_light_sky_contribution = 0.0
	var light := AIR.srgb_to_linear() * energy
	RenderingServer.global_shader_parameter_set("air_light", Vector3(light.r, light.g, light.b))
	# Haze: thin up high, thick in the valleys, brighter towards the sun.
	air.fog_enabled = true
	air.fog_light_color = HAZE
	air.fog_density = 0.00009
	air.fog_sun_scatter = 0.10
	air.fog_sky_affect = 0.15
	air.fog_height = 210.0
	air.fog_height_density = 0.0004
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
		_snow.global_position = (
			camera.global_position - camera.global_basis.z * 34.0 + Vector3.UP * 12.0
		)


func _add_clouds() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var material := ShaderMaterial.new()
	material.shader = SOFT
	material.set_shader_parameter("kind", 3)
	material.set_shader_parameter("puff", PUFF)
	material.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	material.set_shader_parameter("dim", Color(0.855, 0.905, 0.955))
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
	_snow.amount = 420
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.process_material = move
	_snow.draw_pass_1 = flake
	_snow.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
	add_child(_snow)
