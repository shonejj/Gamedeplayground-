class_name Treats
extends Node3D
## A mug of hot chocolate in the hand, with steam: carried around, held in both hands and drunk in
## sips. Also the blanket in a deck chair and the clouds of breath of somebody who rests.

const HANDLE := 0.098  # metres from the middle of the mug to its handle
const SIP_EVERY := 7.5
const SIP := 2.6
const SIPS := 9  # then the mug is empty and goes back into the pack
const CLOUD := preload("res://mountain/world/cloud.png")

var body: RiderBody

var _mug: MeshInstance3D
var _blanket: MeshInstance3D
var _steam: GPUParticles3D
var _breath: GPUParticles3D
var _held := 0.0  # 0 no mug, 1 in the hand
var _drinking := 0.0  # seconds since the last sip began
var _drunk := 0
var _breathe := 0.0
var _cover := 0.0


func _ready() -> void:
	_mug = Kit.put(self, "mug", "sky")
	_blanket = Kit.put(self, "blanket", "sky")
	_mug.visible = false
	_blanket.visible = false
	_steam = _puffs(9, 1.5, 0.34, 0.42)
	_breath = _puffs(5, 1.3, 0.42, 0.30)
	_breath.one_shot = true
	_breath.explosiveness = 0.55


## After the pose, before it is shown.
func hold(delta: float) -> void:
	var rider := body.rider
	var pastime := rider.pastime
	var rests := rider.state == Rider.State.PASTIME
	var takes := rests and pastime.kind == Pastime.Kind.TAKE
	if takes and pastime.time > 0.62 and not pastime.has_mug:
		pastime.has_mug = true
		_held = 1.0
		_drinking = 2.0
		_drunk = 0
		Soundscape.hit("mug", rider.position + Vector3.UP, 0.7)
	var on_foot := rider.state in [Rider.State.WALK, Rider.State.WAIT, Rider.State.PASTIME]
	if pastime.has_mug and (not on_foot or rider.climbing or _drunk >= SIPS):
		pastime.has_mug = false
	_held = move_toward(_held, float(pastime.has_mug), delta * 4.0)
	_mug.visible = _held > 0.02
	_steam.emitting = _held > 0.9
	if _mug.visible:
		_hold_mug(delta, rests and not takes)
	_cover_legs(delta, rests and pastime.kind == Pastime.Kind.CHAIR and pastime.leaving < 0.0)
	_breathe_out(delta, rests and pastime.is_rest())


func _hold_mug(delta: float, sits: bool) -> void:
	var figure := body.figure
	var rider := body.rider
	figure.has_poles = false  # no hand free for them
	var is_busy := sits and (rider.pastime.leaving >= 0.0 or rider.pastime.sweeping >= 0.0)
	_drinking += delta
	if _drinking > SIP_EVERY and rider.speed() < 1.5 and not is_busy:
		_drinking = 0.0
		_drunk += 1
	var up := smoothstep(0.0, 0.8, _drinking) - smoothstep(SIP - 0.9, SIP, _drinking)
	var tips := smoothstep(0.75, 1.1, _drinking) - smoothstep(SIP - 1.2, SIP - 0.8, _drinking)
	var shoulders := figure.shoulders()
	var head := figure.bones[Figure.HEAD]
	var mouth := head * PastimePoses.MOUTH
	var ahead := -head.basis.z
	# Upright whatever the body does. While drinking it tips towards the face.
	var top := (body.basis.transposed() * Vector3.UP).normalized()
	var over := top.rotated(head.basis.x.normalized(), 0.25 + 0.75 * tips)
	var rest := shoulders * Vector3(0.04, -0.25, -0.31)
	var at := rest.lerp(mouth + ahead * 0.062 - over * 0.060, up)
	top = top.lerp(over, up).normalized()
	var inward := (shoulders.basis * Vector3(-0.8, 0.0, -0.45 * (1.0 - up))).slide(top).normalized()
	body.pastimes.grab(1, at - inward * HANDLE, -top)
	var fist := PastimePoses.fist_of(figure, 1).origin
	at = fist + inward * HANDLE
	if rider.speed() < 0.4 and not is_busy:
		# Both hands around it: it is warm.
		body.pastimes.grab(0, at + inward * 0.075 - top * 0.01, -top)
	var turn := Basis(top.cross(inward).normalized(), top, inward)
	var place := Transform3D(turn.scaled_local(Vector3.ONE * maxf(_held, 0.01)), at)
	_mug.global_transform = body.frame() * place
	_steam.global_position = _mug.global_transform * Vector3(0.0, 0.12, 0.0)


func _cover_legs(delta: float, lies: bool) -> void:
	var is_down := lies and body.rider.pastime.time > 0.9
	_cover = move_toward(_cover, float(is_down), delta * (1.6 if is_down else 4.0))
	_blanket.visible = _cover > 0.01
	if _blanket.visible:
		# Drawn up from the feet.
		var t := smoothstep(0.0, 1.0, _cover)
		var there := Transform3D(
			Basis.from_scale(Vector3(1.0, 1.0, t)), Vector3(0, 0.09, -0.96 + 0.96 * t)
		)
		_blanket.global_transform = Transform3D(body.basis, body.position) * there


func _breathe_out(delta: float, rests: bool) -> void:
	_breathe -= delta
	if not rests or _breathe > 0.0:
		return
	_breathe = 3.9
	var head := body.frame() * body.figure.bones[Figure.HEAD]
	_breath.global_position = head * (PastimePoses.MOUTH + Vector3(0.0, 0.0, -0.08))
	(_breath.process_material as ParticleProcessMaterial).direction = (
		-head.basis.z.normalized() + Vector3.UP * 0.35
	)
	_breath.restart()


func _puffs(count: int, life: float, size: float, solid: float) -> GPUParticles3D:
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3.UP
	move.spread = 14.0
	move.initial_velocity_min = 0.25
	move.initial_velocity_max = 0.45
	move.gravity = Vector3(0.10, 0.12, 0.06)
	move.damping_min = 0.2
	move.damping_max = 0.4
	move.angle_max = 360.0
	move.scale_min = 0.6
	move.scale_max = 1.1
	var grow := CurveTexture.new()
	grow.curve = Curve.new()
	grow.curve.add_point(Vector2(0.0, 0.25))
	grow.curve.add_point(Vector2(1.0, 1.0))
	move.scale_curve = grow
	var fade := GradientTexture1D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(1, 1, 1, 0.0))
	fade.gradient.set_color(1, Color(1, 1, 1, 0.0))
	fade.gradient.add_point(0.2, Color(1, 1, 1, solid))
	move.color_ramp = fade
	var look := ShaderMaterial.new()
	look.shader = Weather.SOFT
	look.set_shader_parameter("kind", Soft.PUFF)
	look.set_shader_parameter("puff", CLOUD)
	look.set_shader_parameter("surface_tex", load("res://mountain/world/surface.png"))
	look.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	look.set_shader_parameter("softness", 0.05)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = look
	var made := GPUParticles3D.new()
	made.amount = count
	made.lifetime = life
	made.process_material = move
	made.draw_pass_1 = quad
	made.emitting = false
	made.fixed_fps = 60
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	add_child(made)
	return made
