@tool
class_name Block
extends StaticBody3D
## A solid box for building levels. Set the size and a look; textures repeat by themselves.
##
## The origin is the middle of the TOP face, so the height you type is the height you stand on.

const LOOKS := {
	"grass": ["grass", "dirt_lip", "dirt"],
	"path": ["path", "dirt", "dirt"],
	"stone": ["flagstone", "brick", "brick"],
	"ruin": ["flagstone", "ruin", "ruin"],
	"wood": ["planks", "planks", "planks"],
}

@export var size := Vector3(4, 1, 4):
	set(value):
		size = value.max(Vector3.ONE * 0.1)
		_rebuild()
@export_enum("grass", "path", "stone", "ruin", "wood") var look := "grass":
	set(value):
		look = value
		_rebuild()
## Turn off for flat decoration such as paths on top of other blocks.
@export var solid := true

var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	_rebuild()


static func paint(texture_name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/textures/%s.png" % texture_name)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _mesh == null:
		_mesh = MeshInstance3D.new()
		_shape = CollisionShape3D.new()
		_shape.shape = BoxShape3D.new()
		add_child(_mesh)
		add_child(_shape)
	(_shape.shape as BoxShape3D).size = size
	_shape.disabled = not solid
	_shape.position.y = -size.y / 2.0

	var mesh := ArrayMesh.new()
	var half := size / 2.0
	var names: Array = LOOKS[look]
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	_face(top, Vector3(-half.x, 0, -half.z), Vector3(size.x, 0, 0), Vector3(0, 0, size.z), 0.0)
	top.commit(mesh)
	mesh.surface_set_material(0, paint(names[0]))
	# The first metre of each side gets its own texture, for example grass hanging over dirt.
	var lip := minf(size.y, 1.0)
	_sides(mesh, half, 0.0, lip, names[1])
	if size.y > 1.0:
		_sides(mesh, half, 1.0, size.y - 1.0, names[2])
	_mesh.mesh = mesh


func _sides(mesh: ArrayMesh, half: Vector3, start: float, height: float, texture: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var down := Vector3(0, -height, 0)
	var y := -start
	_face(tool, Vector3(-half.x, y, half.z), Vector3(size.x, 0, 0), down, start)
	_face(tool, Vector3(half.x, y, -half.z), Vector3(-size.x, 0, 0), down, start)
	_face(tool, Vector3(half.x, y, half.z), Vector3(0, 0, -size.z), down, start)
	_face(tool, Vector3(-half.x, y, -half.z), Vector3(0, 0, size.z), down, start)
	tool.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, paint(texture))


func _face(
	tool: SurfaceTool, corner: Vector3, right: Vector3, down: Vector3, v_start: float
) -> void:
	var normal := down.cross(right).normalized()
	for step: Vector2 in [
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
	]:
		tool.set_normal(normal)
		var u := step.x * right.length()
		tool.set_uv(Vector2(u, v_start + step.y * down.length()))
		tool.add_vertex(corner + right * step.x + down * step.y)
