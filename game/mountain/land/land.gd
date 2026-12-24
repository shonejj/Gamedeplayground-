class_name Land
extends Node3D
## The mountain: draws the ground, and answers "how high is it here?" for everything that moves.
## All data comes from tools/world/make_world.py.

const HALF := 1024.0
const CELL := 2.0
const COUNT := 1025
const FAR_HALF := 6144.0
const FAR_CELL := 12.0
const FAR_COUNT := 1025
const CHUNK := 128.0
const DETAIL: Array[int] = [64, 32, 16, 8]  # squares along a chunk side, near to far
const DETAIL_RANGE: Array[float] = [210.0, 420.0, 800.0]
const WORLD := "res://mountain/world/"

static var places: Dictionary

## Floors that are not ground: station decks and bridges.
var decks: Array[Deck] = []
var ground: ShaderMaterial
## Round things to bump into: Vector4(x, z, radius, top) by 8 m square.
var _solids := {}
var _heights: PackedFloat32Array  # including the tops of rocks
var _ground: PackedFloat32Array
var _ways: Image
var _cover: Image
var _chunks: Array[MeshInstance3D] = []
var _meshes: Array[ArrayMesh] = []
var _next := 0


## A flat, sloped or hanging floor.
class Deck:
	const ROLL := 0.35  # how much a bridge tips over when it swings, in radians per metre

	var centre: Vector3
	var yaw: float
	var half: Vector2
	var slope := 0.0  # rise per metre along z
	var sag := 0.0
	var step := 3.0  # how far below the floor you can be and still step up onto it
	var is_bridge := false
	var dip := PackedFloat32Array()  # how far a bridge hangs through, from end to end
	var swing := 0.0  # how far the middle of a bridge is out to the side just now

	func height(at: Vector3) -> float:
		var p := (at - centre).rotated(Vector3.UP, -yaw)
		if absf(p.z) > half.y:
			return -INF
		var aside := out(p.z)
		p.x -= aside
		if absf(p.x) > half.x:
			return -INF
		var t := p.z / half.y
		var floor_y := centre.y + slope * p.z - sag * (1.0 - t * t)
		if not dip.is_empty():
			var k := (t * 0.5 + 0.5) * (dip.size() - 1)
			var i := mini(int(k), dip.size() - 2)
			floor_y -= lerpf(dip[i], dip[i + 1], k - i) + p.x * aside * ROLL
		return floor_y

	## Pushes a point out of the space under a station, to the nearest side. Zero when it is outside.
	func push_out(at: Vector3, room: float) -> Vector3:
		if is_bridge or slope != 0.0 or at.y > centre.y - 0.8 or at.y < centre.y - 9.0:
			return Vector3.ZERO
		var p := (at - centre).rotated(Vector3.UP, -yaw)
		var deep := Vector2(half.x + room - absf(p.x), half.y + room - absf(p.z))
		if deep.x <= 0.0 or deep.y <= 0.0:
			return Vector3.ZERO
		var out_of := Vector3(signf(p.x) * deep.x, 0.0, 0.0)
		if deep.y < deep.x:
			out_of = Vector3(0.0, 0.0, signf(p.z) * deep.y)
		return out_of.rotated(Vector3.UP, yaw)

	## How far the floor has swung to the side, so many metres from its middle.
	func out(along: float) -> float:
		return swing * cos(along / half.y * PI / 2.0)

	## The same point, kept between the railings.
	func between_rails(at: Vector3) -> Vector3:
		var p := (at - centre).rotated(Vector3.UP, -yaw)
		var aside := out(p.z)
		p.x = clampf(p.x, aside + 0.9 - half.x, aside + half.x - 0.9)  # an arm away from the ropes
		return centre + p.rotated(Vector3.UP, yaw)


static func load_places() -> void:
	if places.is_empty():
		places = JSON.parse_string(FileAccess.get_file_as_string(WORLD + "places.json"))


static func read_floats(file: String, count: int) -> PackedFloat32Array:
	var packed := FileAccess.get_file_as_bytes(WORLD + file)
	return packed.decompress(count * 4, FileAccess.COMPRESSION_GZIP).to_float32_array()


## As above when the amount is not known in advance.
static func read_rows(file: String) -> PackedFloat32Array:
	var packed := FileAccess.get_file_as_bytes(WORLD + file)
	return packed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).to_float32_array()


static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _enter_tree() -> void:
	load_places()
	_ground = read_floats("height.bin", COUNT * COUNT)
	# Rocks stick out of the ground. Feet and skis go over their tops.
	_heights = _ground.duplicate()
	var rocks := read_floats("stand.bin", COUNT * COUNT)
	for i in rocks.size():
		if rocks[i] > 0.0:
			_heights[i] += rocks[i]
	_cover = (load(WORLD + "cover.png") as Texture2D).get_image()
	if _cover.is_compressed():
		_cover.decompress()


func _ready() -> void:
	var surface: Texture2D = load(WORLD + "surface.png")
	var rock: Texture2D = load(WORLD + "rock.png")
	for squares in DETAIL:
		_meshes.append(_grid(squares, CHUNK, 14.0))
	ground = ShaderMaterial.new()
	ground.shader = preload("res://mountain/land/ground.gdshader")
	ground.set_shader_parameter("height_tex", _height_texture(_ground, COUNT))
	ground.set_shader_parameter("surface_tex", surface)
	ground.set_shader_parameter("cover_tex", load(WORLD + "cover.png"))
	ground.set_shader_parameter("path_tex", load(WORLD + "path.png"))
	var ways: Texture2D = load(WORLD + "path_way.png")
	_ways = ways.get_image()
	ground.set_shader_parameter("path_way_tex", ways)
	ground.set_shader_parameter("snow_tex", load(WORLD + "snow.png"))
	ground.set_shader_parameter("ice_tex", load(WORLD + "ice.png"))
	ground.set_shader_parameter("spark_tex", load(WORLD + "snow.png"))
	ground.set_shader_parameter("tracks_tex", load(WORLD + "tracks.png"))
	ground.set_shader_parameter("lines_tex", load(WORLD + "lines.png"))
	ground.set_shader_parameter("rock_tex", rock)
	var side := int(2.0 * HALF / CHUNK)
	for row in side:
		for col in side:
			var chunk := MeshInstance3D.new()
			chunk.position = Vector3((col + 0.5) * CHUNK - HALF, 0.0, (row + 0.5) * CHUNK - HALF)
			chunk.material_override = ground
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var span := _span(chunk.position)
			chunk.custom_aabb = AABB(
				Vector3(-CHUNK / 2.0, span.x - 14.0, -CHUNK / 2.0),
				Vector3(CHUNK, span.y - span.x + 14.0, CHUNK)
			)
			chunk.mesh = _meshes[-1]
			add_child(chunk)
			_chunks.append(chunk)
	_add_far(rock)
	_add_decks()


func _process(_delta: float) -> void:
	# A few chunks per frame: pick how detailed each one needs to be.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for i in 32:
		_next = (_next + 1) % _chunks.size()
		_refine(_chunks[_next], camera.global_position)


## Give every chunk the right detail at once, after a jump to another place.
func refresh(from: Vector3) -> void:
	for chunk in _chunks:
		_refine(chunk, from)


func _refine(chunk: MeshInstance3D, from: Vector3) -> void:
	var box := chunk.custom_aabb
	var middle := chunk.position + box.get_center()
	var away := from.distance_to(middle) - CHUNK * 0.6
	var level := 0
	while level < DETAIL_RANGE.size() and away > DETAIL_RANGE[level]:
		level += 1
	if chunk.mesh != _meshes[level]:
		chunk.mesh = _meshes[level]


## Ground height, without decks and bridges.
func height_at(x: float, z: float) -> float:
	var u := clampf((x + HALF) / CELL, 0.0, COUNT - 1.001)
	var v := clampf((z + HALF) / CELL, 0.0, COUNT - 1.001)
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	var k := j * COUNT + i
	var top := _heights[k] * (1.0 - a) + _heights[k + 1] * a
	var bottom := _heights[k + COUNT] * (1.0 - a) + _heights[k + COUNT + 1] * a
	return top * (1.0 - b) + bottom * b


## Rounder ground for skis, which bridge small dips. x: height, y and z: how many metres it rises
## per metre to the east and to the south. No kinks anywhere, so nothing that follows it shakes.
func round_at(x: float, z: float) -> Vector3:
	var u := clampf((x + HALF) / CELL, 1.0, COUNT - 3.001)
	var v := clampf((z + HALF) / CELL, 1.0, COUNT - 3.001)
	var i := int(u)
	var j := int(v)
	var a := u - i
	var b := v - j
	# Weights of four neighbours (a uniform cubic B-spline), and how fast each weight changes.
	var c := 1.0 - a
	var w0 := c * c * c / 6.0
	var w1 := (3.0 * a * a * a - 6.0 * a * a + 4.0) / 6.0
	var w3 := a * a * a / 6.0
	var w2 := 1.0 - w0 - w1 - w3
	var d0 := -0.5 * c * c
	var d1 := 1.5 * a * a - 2.0 * a
	var d3 := 0.5 * a * a
	var d2 := -d0 - d1 - d3
	var e := 1.0 - b
	var high := Vector4(
		e * e * e / 6.0, (3.0 * b * b * b - 6.0 * b * b + 4.0) / 6.0, 0.0, b * b * b / 6.0
	)
	high.z = 1.0 - high.x - high.y - high.w
	var steep := Vector4(-0.5 * e * e, 1.5 * b * b - 2.0 * b, 0.0, 0.5 * b * b)
	steep.z = -steep.x - steep.y - steep.w
	var out := Vector3.ZERO
	var k := (j - 1) * COUNT + i - 1
	for row in 4:
		var h0 := _heights[k]
		var h1 := _heights[k + 1]
		var h2 := _heights[k + 2]
		var h3 := _heights[k + 3]
		var middle := h0 * w0 + h1 * w1 + h2 * w2 + h3 * w3
		out.x += middle * high[row]
		out.y += (h0 * d0 + h1 * d1 + h2 * d2 + h3 * d3) * high[row]
		out.z += middle * steep[row]
		k += COUNT
	return Vector3(out.x, out.y / CELL, out.z / CELL)


## Whether this spot lies on a prepared run, where the snow is firm.
func is_groomed(at: Vector3) -> bool:
	var spot := Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * HALF) / CELL).round())
	if not Rect2i(Vector2i.ZERO, _ways.get_size()).has_point(spot):
		return false
	var way := _ways.get_pixelv(spot)
	return roundi(way.g * 2.55) == 1 and way.b > 0.5


## Which way the ground faces, averaged over a small area so skis run smoothly.
func normal_at(x: float, z: float, reach := 1.5) -> Vector3:
	var dx := height_at(x - reach, z) - height_at(x + reach, z)
	var dz := height_at(x, z - reach) - height_at(x, z + reach)
	return Vector3(dx, 2.0 * reach, dz).normalized()


## The floor under a point: ground, deck or bridge.
func floor_at(at: Vector3) -> float:
	var height := height_at(at.x, at.z)
	for deck in decks:
		if absf(deck.centre.x - at.x) + absf(deck.centre.z - at.z) > 110.0:
			continue
		var top := deck.height(at)
		if top > height and at.y > top - deck.step:
			height = top
	return height


func deck_at(at: Vector3) -> Deck:
	for deck in decks:
		if absf(deck.centre.x - at.x) + absf(deck.centre.z - at.z) > 110.0:
			continue
		var top := deck.height(at)
		if top > height_at(at.x, at.z) and at.y > top - deck.step:
			return deck
	return null


## r: rock, g: groomed run, b: ice.
func cover_at(x: float, z: float) -> Color:
	var size := _cover.get_width()
	var u := clampi(int((x + HALF) / (2.0 * HALF) * size), 0, size - 1)
	var v := clampi(int((z + HALF) / (2.0 * HALF) * size), 0, size - 1)
	return _cover.get_pixel(u, v)


func add_solid(at: Vector3, radius: float, top: float) -> void:
	var key := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	if key not in _solids:
		_solids[key] = PackedVector4Array()
	_solids[key].append(Vector4(at.x, at.z, radius, top))


## The nearest solid thing touching a circle, as (x, z, overlap, gap), or an empty vector.
func touching(at: Vector3, radius: float) -> Vector4:
	var best := Vector4.ZERO
	var middle := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	for dz: int in [-1, 0, 1]:
		for dx: int in [-1, 0, 1]:
			for solid: Vector4 in _solids.get(middle + Vector2i(dx, dz), PackedVector4Array()):
				if at.y > solid.w:
					continue
				var overlap := solid.z + radius - Vector2(at.x - solid.x, at.z - solid.y).length()
				if overlap > best.z:
					best = Vector4(solid.x, solid.y, overlap, 0.0)
	return best


func _height_texture(heights: PackedFloat32Array, count: int) -> ImageTexture:
	var image := Image.create_from_data(
		count, count, false, Image.FORMAT_RF, heights.to_byte_array()
	)
	return ImageTexture.create_from_image(image)


func _span(middle: Vector3) -> Vector2:
	var low := INF
	var high := -INF
	var c0 := int((middle.x - CHUNK / 2.0 + HALF) / CELL)
	var r0 := int((middle.z - CHUNK / 2.0 + HALF) / CELL)
	for row in range(r0, r0 + 65, 4):
		for col in range(c0, c0 + 65, 4):
			var h := _ground[row * COUNT + col]
			low = minf(low, h)
			high = maxf(high, h)
	return Vector2(low - 8.0, high + 8.0)


## A flat square of triangles with a hanging edge that hides gaps between neighbours.
func _grid(squares: int, size: float, skirt: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	var side := squares + 1
	var step := size / squares
	for row in side:
		for col in side:
			points.append(Vector3(col * step - size / 2.0, 0.0, row * step - size / 2.0))
	for row in squares:
		for col in squares:
			var k := row * side + col
			if (row + col) % 2 == 0:
				order.append_array([k, k + 1, k + side + 1, k, k + side + 1, k + side])
			else:
				order.append_array([k, k + 1, k + side, k + 1, k + side + 1, k + side])
	if skirt > 0.0:
		var edge := PackedInt32Array()
		for i in squares:
			edge.append(i)
		for i in squares:
			edge.append(i * side + squares)
		for i in squares:
			edge.append(squares * side + squares - i)
		for i in squares:
			edge.append((squares - i) * side)
		var base := points.size()
		for k in edge:
			points.append(points[k] - Vector3(0.0, skirt, 0.0))
		for i in edge.size():
			var j := (i + 1) % edge.size()
			order.append_array([edge[i], base + i, edge[j], edge[j], base + i, base + j])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_far(rock: Texture2D) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://mountain/land/far.gdshader")
	var heights := read_floats("far_height.bin", FAR_COUNT * FAR_COUNT)
	material.set_shader_parameter("height_tex", _height_texture(heights, FAR_COUNT))
	material.set_shader_parameter("far_tex", load(WORLD + "far.png"))
	material.set_shader_parameter("rock_tex", rock)
	material.set_shader_parameter("snow_tex", load(WORLD + "snow.png"))
	var size := 1536.0
	var grid := _grid(64, size, 0.0)
	for row in 8:
		for col in 8:
			var piece := MeshInstance3D.new()
			piece.position = Vector3(
				(col + 0.5) * size - FAR_HALF, 0.0, (row + 0.5) * size - FAR_HALF
			)
			piece.mesh = grid
			piece.material_override = material
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.custom_aabb = AABB(
				Vector3(-size / 2.0, 0.0, -size / 2.0), Vector3(size, 2600.0, size)
			)
			add_child(piece)


func _add_decks() -> void:
	for lift: Dictionary in places.lifts:
		var first := vec(lift.supports[0].p)
		var last := vec(lift.supports[-1].p)
		var yaw := atan2(first.x - last.x, first.z - last.z)
		for stop: String in lift.stops:
			var pad: Array = places.pads[stop]
			var big: bool = stop in ["base", "highdeck"]
			var left := 9.0 if big else 8.0
			var right := 18.0 if big else 11.0
			var middle := Vector3(pad[0], pad[1] + 2.2, pad[2])
			var deck := Deck.new()
			deck.yaw = yaw
			deck.half = Vector2((left + right) / 2.0, 12.0 if big else 8.0)
			deck.centre = middle + Vector3((right - left) / 2.0, 0.0, 0.0).rotated(Vector3.UP, yaw)
			decks.append(deck)
			var stairs := Deck.new()
			stairs.yaw = yaw - PI / 2.0
			stairs.half = Vector2(3.5, 2.7)
			stairs.slope = 0.44
			stairs.centre = middle + Vector3(right + 2.6, -1.1, 0.0).rotated(Vector3.UP, yaw)
			decks.append(stairs)
	for bridge: Dictionary in places.bridges:
		var a := vec(bridge.a)
		var b := vec(bridge.b)
		var way := b - a
		var deck := Deck.new()
		deck.is_bridge = true
		deck.step = 1.6
		deck.yaw = atan2(way.x, way.z)
		var length := Vector2(way.x, way.z).length()
		deck.half = Vector2(1.9, length / 2.0)
		deck.slope = way.y / length
		deck.sag = length * 0.045
		deck.centre = (a + b) / 2.0 + Vector3.UP * 0.35
		decks.append(deck)
