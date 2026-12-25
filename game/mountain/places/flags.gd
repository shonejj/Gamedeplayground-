class_name Flags
extends Node3D
## The checkpoints: tall flags all over the mountain. Reach one and its cloth goes up.

signal raised(id: String, place: String)
signal arrived(place: String)

const REACH := 9.0
const GREY := Color("aeb9c6")
const COLOURS: Array[Color] = [Color("e0533a"), Color("3b6fd1"), Color("f0b429"), Color("2fa39b")]
const LOW := 1.7
const HIGH := 8.0

@export var land: Land
@export var rider: Rider

var _cloths := {}
var _inside := ""


func _ready() -> void:
	var poles: Array[Transform3D] = []
	var i := 0
	for flag: Dictionary in Land.places.flags:
		var at := spot(flag)
		for out: Vector2 in [
			Vector2(0.4, 0.4), Vector2(-0.4, 0.4), Vector2(0.4, -0.4), -Vector2(0.4, 0.4)
		]:
			at.y = minf(at.y, land.height_at(at.x + out.x, at.z + out.y))  # no foot in the air
		poles.append(Transform3D(Basis.IDENTITY, at))
		land.add_solid(at, 0.35, at.y + 9.0)
		var cloth := MeshInstance3D.new()
		cloth.mesh = Kit.mesh("flag_cloth")
		var look := ShaderMaterial.new()
		look.shader = preload("res://mountain/places/cloth.gdshader")
		look.set_shader_parameter("tint", GREY)
		for part: String in ["stuff_tex", "shape_tex"]:
			look.set_shader_parameter(part, Kit.material("sky").get_shader_parameter(part))
		cloth.material_override = look
		cloth.position = at + Vector3.UP * LOW
		add_child(cloth)
		_cloths[flag.id] = cloth
		cloth.set_meta(&"colour", COLOURS[i % COLOURS.size()])
		if flag.id in Journey.flags:
			_show_raised(cloth)
		i += 1
	Kit.many(self, "flag_pole", poles, "sky")


func spot(flag: Dictionary) -> Vector3:
	var at := Land.vec(flag.p)
	at.y = land.height_at(at.x, at.z)
	return at


func _physics_process(_delta: float) -> void:
	for flag: Dictionary in Land.places.flags:
		var at := spot(flag)
		var flat := Vector2(at.x - rider.position.x, at.z - rider.position.z).length()
		var reach := REACH * (2.4 if rider.state == Rider.State.GLIDE else 1.3)
		var is_here := flat < reach and absf(rider.position.y - at.y) < 13.0
		if is_here and _inside != flag.id:
			_inside = flag.id
			if Journey.reach(flag.id):
				_raise(_cloths[flag.id])
				raised.emit(flag.id, flag.name)
			else:
				arrived.emit(flag.name)
		elif not is_here and _inside == flag.id and flat > reach + 22.0:
			_inside = ""


func reset() -> void:
	_inside = ""
	for cloth: MeshInstance3D in _cloths.values():
		cloth.position.y = land.height_at(cloth.position.x, cloth.position.z) + LOW
		(cloth.material_override as ShaderMaterial).set_shader_parameter("tint", GREY)


func _show_raised(cloth: MeshInstance3D) -> void:
	cloth.position.y = land.height_at(cloth.position.x, cloth.position.z) + HIGH
	(cloth.material_override as ShaderMaterial).set_shader_parameter(
		"tint", cloth.get_meta(&"colour")
	)


func _raise(cloth: MeshInstance3D) -> void:
	var look: ShaderMaterial = cloth.material_override
	var top := land.height_at(cloth.position.x, cloth.position.z) + HIGH
	var tween := create_tween().set_parallel()
	tween.tween_property(cloth, "position:y", top, 1.6).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	tween.tween_property(look, "shader_parameter/tint", cloth.get_meta(&"colour"), 0.5)
	Sfx.play("flag", 0.0)
