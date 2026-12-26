class_name CloudSea
extends MeshInstance3D
## A sea of clouds in the valleys around the mountain, with the peaks as islands. The shader does
## the work. Inside of it there is only bright mist, which is the haze of the whole picture made
## thicker.

const DEEP := 190.0  # from its highest top down to its bottom
const RINGS := 26
const SPOKES := 32
const STEPS := {"forward_plus": 10, "mobile": 6, "gl_compatibility": 5}
const MIST := 0.0045  # this thick inside, so one sees about 200 m
const PICTURE := 640  # points along one side of the heights the shader knows

var land: Land
var top := 0.0
var much := 0.0

var _look := ShaderMaterial.new()


func _ready() -> void:
	# Above the village and the lake, below the station where the game begins.
	top = lerpf(Land.places.pads.village[1], Land.places.pads.highdeck[1], 0.62)
	mesh = _disc()
	custom_aabb = AABB(Vector3.ONE * -Land.FAR_HALF, Vector3.ONE * Land.FAR_HALF * 2.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shader = preload("res://mountain/land/cloud_sea.gdshader")
	_look.render_priority = -20  # everything else one can see through lies in front of it
	_look.set_shader_parameter("clouds", load("res://mountain/world/clouds.png"))
	_look.set_shader_parameter("near_heights", _heights("height.bin", Land.COUNT))
	_look.set_shader_parameter("far_heights", _heights("far_height.bin", Land.FAR_COUNT))
	_look.set_shader_parameter("to_sun", Land.vec(Land.places.to_sun).normalized())
	_look.set_shader_parameter("steps", STEPS[RenderingServer.get_current_rendering_method()])
	material_override = _look


## The colours of its sunny and its shady side, as light.
func paint(bright: Color, dim: Color) -> void:
	_look.set_shader_parameter("bright", Vector3(bright.r, bright.g, bright.b))
	_look.set_shader_parameter("dim", Vector3(dim.r, dim.g, dim.b))


## How deep a place is in the clouds: 0 outside, 1 in the middle of them.
func inside(at: Vector3) -> float:
	if much < 0.01 or at.y > top + 60.0 or at.y < top - DEEP - 60.0:
		return 0.0
	var room := smoothstep(20.0, 150.0, top - land.height_at(at.x, at.z))
	var down := smoothstep(-55.0, 20.0, top - at.y) * smoothstep(-55.0, 20.0, at.y - top + DEEP)
	room *= smoothstep(Land.HALF, Land.HALF * 1.3, maxf(absf(at.x), absf(at.z)))
	return down * room * smoothstep(0.1, 0.8, much)


## Coarser than the ground and with half as many bits: numbers a browser can blend.
func _heights(file: String, count: int) -> ImageTexture:
	var numbers := Land.read_floats(file, count * count).to_byte_array()
	var image := Image.create_from_data(count, count, false, Image.FORMAT_RF, numbers)
	image.resize(PICTURE, PICTURE, Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_RH)
	return ImageTexture.create_from_image(image)


## Rings that lie closer together near the middle, where the camera is.
func _disc() -> ArrayMesh:
	var points := PackedVector3Array([Vector3.ZERO])
	var order := PackedInt32Array()
	for ring in range(1, RINGS + 1):
		for i in SPOKES:
			var way := Vector2.from_angle(i * TAU / SPOKES) * pow(float(ring) / RINGS, 3.0)
			points.append(Vector3(way.x, 0.0, way.y))
			var here := 1 + (ring - 1) * SPOKES
			var next := (i + 1) % SPOKES
			if ring == 1:
				order.append_array([0, here + i, here + next])
			else:
				var before := here - SPOKES
				order.append_array([before + i, here + i, here + next])
				order.append_array([before + i, here + next, before + next])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
