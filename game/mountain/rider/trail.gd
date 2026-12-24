class_name Trail
extends MeshInstance3D
## Two ski tracks pressed into the snow behind the rider, fading with age.

const LENGTH := 260
const GAP := 0.7

@export var rider: Rider

var _marks: Array[Transform3D] = []  # origin and side direction; a zero side ends the line
var _drawn := ImmediateMesh.new()
var _far := 0.0


func _ready() -> void:
	mesh = _drawn
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = look


func _physics_process(delta: float) -> void:
	var on_ground := rider.state == Rider.State.SKI and rider.land.deck_at(rider.position) == null
	_far += rider.speed() * delta
	if on_ground and _far > GAP:
		_far = 0.0
		var side := rider.velocity.cross(rider.up).normalized()
		_marks.append(Transform3D(Basis(side, Vector3.UP, Vector3.BACK), rider.position))
	elif not on_ground and not _marks.is_empty() and _marks[-1].basis.x != Vector3.ZERO:
		_marks.append(Transform3D(Basis(Vector3.ZERO, Vector3.UP, Vector3.BACK), rider.position))
	else:
		return
	if _marks.size() > LENGTH:
		_marks = _marks.slice(_marks.size() - LENGTH)
	_draw_tracks()


func _draw_tracks() -> void:
	_drawn.clear_surfaces()
	if _marks.size() < 3:
		return
	_drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var land := rider.land
	var any := false
	for i in _marks.size() - 1:
		var a := _marks[i]
		var b := _marks[i + 1]
		if a.basis.x == Vector3.ZERO or b.basis.x == Vector3.ZERO:
			continue
		any = true
		for lane: float in [-0.24, 0.24]:
			var corners: Array[Vector3] = []
			for mark: Transform3D in [a, b]:
				for edge: float in [-0.11, 0.11]:
					var p := mark.origin + mark.basis.x * (lane + edge)
					p.y = maxf(land.height_at(p.x, p.z), mark.origin.y - 0.1) + 0.05
					corners.append(p)
			for k: int in [0, 1, 2, 1, 3, 2]:
				var age := float(i + (1 if k > 1 else 0)) / _marks.size()
				_drawn.surface_set_color(Color(0.42, 0.54, 0.74, 0.62 * minf(age * 3.0, 1.0)))
				_drawn.surface_add_vertex(corners[k])
	if not any:
		_drawn.surface_set_color(Color.TRANSPARENT)
		for k in 3:
			_drawn.surface_add_vertex(Vector3.ZERO)
	_drawn.surface_end()
