class_name Powder
extends Node3D
## Snow thrown up by skis and landings, the shadow under a flying rider, and wind and ski sounds.

const FLAKE := preload("res://mountain/world/flake.png")

@export var rider: Rider

var _spray: GPUParticles3D
var _burst: GPUParticles3D
var _shade: MeshInstance3D
var _wind := AudioStreamPlayer.new()
var _hiss := AudioStreamPlayer.new()


func _ready() -> void:
	_spray = _make_snow(150, 0.9, 0.30, 1.0)
	_spray.emitting = true
	_burst = _make_snow(56, 0.95, 0.40, 1.6)
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	rider.landed.connect(_on_landed)
	rider.bumped.connect(_puff)

	_shade = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.6
	quad.orientation = PlaneMesh.FACE_Y
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.20, 0.32, 0.55, 0.55)
	look.albedo_texture = FLAKE
	quad.material = look
	_shade.mesh = quad
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)

	for pair: Array in [[_wind, "wind"], [_hiss, "ski"]]:
		var voice: AudioStreamPlayer = pair[0]
		voice.stream = load("res://mountain/sound/%s.ogg" % pair[1])
		voice.volume_linear = 0.0
		voice.bus = &"Effects"
		add_child(voice)
		voice.play()


func _process(delta: float) -> void:
	var speed := rider.speed()
	var on_skis := rider.state == Rider.State.SKI
	var side := absf(rider.velocity.normalized().cross(rider.forward()).y) if speed > 1.0 else 0.0
	var push := (
		clampf((speed - 4.0) / 18.0, 0.0, 1.0)
		* (0.25 + side * 1.8 + (0.6 if rider.drifting else 0.0))
	)
	_spray.amount_ratio = clampf(push, 0.0, 1.0) if on_skis else 0.0
	_spray.emitting = on_skis and push > 0.02
	_spray.position = rider.visible_position + Vector3.UP * 0.15 - rider.forward() * 0.5
	var throw: ParticleProcessMaterial = _spray.process_material
	throw.direction = (rider.velocity.normalized() * 0.7 + Vector3.UP * 0.7).normalized()
	throw.initial_velocity_max = 1.5 + speed * 0.32

	var flying := rider.state == Rider.State.AIR or rider.state == Rider.State.GLIDE
	_shade.visible = flying and rider.height > 0.6
	if _shade.visible:
		var at := rider.visible_position
		at.y = rider.land.floor_at(at) + 0.25
		var up := rider.land.normal_at(at.x, at.z, 2.0)
		var size := 1.0 + rider.height * 0.035
		_shade.transform = Transform3D(
			Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * size), at
		)

	var gust := 0.05 + clampf(speed / 30.0, 0.0, 1.0) * (0.55 if flying else 0.32)
	_wind.volume_linear = lerpf(_wind.volume_linear, gust, 1.0 - exp(-3.0 * delta))
	_wind.pitch_scale = lerpf(
		_wind.pitch_scale, 0.85 + clampf(speed / 40.0, 0.0, 0.6), 1.0 - exp(-2.0 * delta)
	)
	var hiss := clampf(speed / 22.0, 0.0, 1.0) * (0.18 + push * 0.4) if on_skis else 0.0
	_hiss.volume_linear = lerpf(_hiss.volume_linear, hiss, 1.0 - exp(-10.0 * delta))


func _on_landed(hard: float) -> void:
	if hard > 2.5:
		_puff()


func _puff() -> void:
	_burst.position = rider.position + Vector3.UP * 0.2
	_burst.restart()


func _make_snow(amount: int, life: float, size: float, wild: float) -> GPUParticles3D:
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	move.emission_sphere_radius = 0.35
	move.direction = Vector3.UP
	move.spread = 48.0 if wild > 1.2 else 26.0
	move.initial_velocity_min = 1.0
	move.initial_velocity_max = 5.0
	move.gravity = Vector3(0, -7.0, 0)
	move.damping_min = 0.6
	move.damping_max = 1.6
	move.scale_min = 0.5
	move.scale_max = 1.7
	var fade := CurveTexture.new()
	fade.curve = Curve.new()
	fade.curve.add_point(Vector2(0, 0.5))
	fade.curve.add_point(Vector2(0.25, 1.0))
	fade.curve.add_point(Vector2(1, 0.0))
	move.scale_curve = fade
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * size
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.97, 0.985, 1.0, 0.8)
	look.albedo_texture = FLAKE
	flake.material = look
	var snow := GPUParticles3D.new()
	snow.amount = amount
	snow.lifetime = life
	snow.process_material = move
	snow.draw_pass_1 = flake
	snow.emitting = false
	snow.visibility_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	add_child(snow)
	return snow
