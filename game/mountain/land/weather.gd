class_name Weather
extends Node3D
## Sun, sky, haze, drifting clouds and falling snow.

const CLOUDS := 46
const SUN := 0.54

var _sun: DirectionalLight3D
var _clouds: MultiMesh
var _homes: Array[Vector4] = []
var _snow: GPUParticles3D
var _time := 0.0


func _ready() -> void:
	var to_sun := Land.vec(Land.places.to_sun)
	_sun = DirectionalLight3D.new()
	var sun := _sun
	sun.look_at_from_position(to_sun, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.935, 0.84)
	sun.light_energy = SUN
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_split_1 = 0.45
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.2
	add_child(sun)

	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color(0.30, 0.52, 0.80)
	paint.sky_horizon_color = Color(0.72, 0.83, 0.94)
	paint.ground_bottom_color = Color(0.70, 0.80, 0.90)
	paint.ground_horizon_color = Color(0.80, 0.88, 0.95)
	paint.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = paint
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.75, 0.95)
	env.ambient_light_energy = 0.38
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.78, 0.92)
	env.fog_density = 0.00024
	env.fog_sun_scatter = 0.12
	env.fog_sky_affect = 0.4
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_add_clouds()
	_add_snow()


func set_shadows(on: bool) -> void:
	_sun.shadow_enabled = on
	# A light with shadows is added in a second pass, after the picture is already stored in screen
	# colours, and comes out much brighter. Make up for it when there are none.
	_sun.light_energy = SUN if on else SUN * 2.6


func _process(delta: float) -> void:
	_time += delta
	for i in _homes.size():
		var home := _homes[i]
		var x := wrapf(home.x + _time * (1.5 + home.w * 0.02), -1900.0, 1900.0)
		var fade := clampf((1900.0 - absf(x)) / 300.0, 0.0, 1.0)
		var size := Vector3(home.w, home.w * 0.5, home.w)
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
	material.shader = preload("res://mountain/land/cloud.gdshader")
	material.set_shader_parameter("puff", load("res://mountain/world/cloud.png"))
	_clouds = MultiMesh.new()
	_clouds.transform_format = MultiMesh.TRANSFORM_3D
	_clouds.use_colors = true
	_clouds.mesh = quad
	_clouds.instance_count = CLOUDS
	var random := RandomNumberGenerator.new()
	random.seed = 4
	for i in CLOUDS:
		# Some fill the gorge and valley, others hang around the peaks.
		var deep := i % 3 == 0
		var spot := Vector4(
			random.randf_range(-1900, 1900), 0.0, random.randf_range(-1500, 1500), 0.0
		)
		spot.y = random.randf_range(190, 300) if deep else random.randf_range(380, 760)
		spot.w = random.randf_range(60, 130) if deep else random.randf_range(90, 230)
		_homes.append(spot)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _clouds
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2200, 0, -1800), Vector3(4400, 1200, 3600))
	add_child(node)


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
	move.scale_min = 0.5
	move.scale_max = 1.3
	var flake := QuadMesh.new()
	flake.size = Vector2(0.17, 0.17)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(1, 1, 1, 0.8)
	look.albedo_texture = load("res://mountain/world/flake.png")
	flake.material = look
	_snow = GPUParticles3D.new()
	_snow.amount = 420
	_snow.lifetime = 9.0
	_snow.preprocess = 9.0
	_snow.process_material = move
	_snow.draw_pass_1 = flake
	_snow.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
	add_child(_snow)
