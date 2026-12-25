class_name Rink
extends Node3D
## The swept ice on Mirror Lake: snow banks around the fields, two goals with a puck, and
## lanterns along the trail around the lake.

const BANK_LONG := 2.7  # metres of edge for each heap of snow
const GOAL := Vector2(1.55, 1.05)  # half its width, and its depth
const GOAL_LINE := 17.5  # from the middle of the field
const LANTERNS := 62

var land: Land
var rider: Rider
var puck := Puck.new()


func _ready() -> void:
	for oval in land.ovals:
		_pile_snow(oval)
	_set_goals()
	_light_the_trail()


func _pile_snow(oval: Oval) -> void:
	var heaps: Array[Transform3D] = []
	var count := int(oval.length / BANK_LONG)
	for i in count:
		var place := oval.along((i + 0.5) * oval.length / count)
		if oval.gaps.is_empty() or not _is_in_gap(oval, place.origin):
			var turn := place.basis * Basis(Vector3.UP, PI / 2.0 + (PI if i % 2 else 0.0))
			var high := 0.85 + 0.25 * sin(i * 2.4)
			heaps.append(
				Transform3D(turn * Basis.from_scale(Vector3(1.0, high, 1.0)), place.origin)
			)
	Kit.many(self, "bank", heaps).visibility_range_end = 700.0


func _is_in_gap(oval: Oval, at: Vector3) -> bool:
	for gap in oval.gaps:
		if gap.distance_to(at) < Oval.GAP + BANK_LONG * 0.45:
			return true
	return false


func _set_goals() -> void:
	var field := land.ovals[1]
	var spots: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var at := field.middle + Vector3(GOAL_LINE * side, 0.0, 0.0)
		spots.append(Transform3D(Basis(Vector3.UP, side * PI / 2.0), at))
		land.add_solid(at + Vector3(0.6 * side, 0.0, 0.0), 0.8, at.y + 1.4)
	Kit.many(self, "goal", spots).visibility_range_end = 420.0
	puck.rider = rider
	puck.field = field
	puck.goals = spots
	puck.goal_size = GOAL
	add_child(puck)


## Around the whole lake, on the outer side of the trail.
func _light_the_trail() -> void:
	var trail: Array = Land.places.ice.trail
	var spots: Array[Transform3D] = []
	var glows: Array[Transform3D] = []
	for i in LANTERNS:
		var way := Vector2.from_angle(i * TAU / LANTERNS)
		var at := Vector3(
			trail[0] + way.x * (trail[2] + 3.4), 0.0, trail[1] + way.y * (trail[3] + 3.4)
		)
		at.y = land.height_at(at.x, at.z)
		if land.touching(at, 1.0) != Vector4.ZERO:
			continue
		spots.append(Transform3D(Basis(Vector3.UP, i * 1.7), at))
		glows.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.5), at + Vector3.UP * 0.4))
	Kit.scatter(self, "ice_lantern", spots, 380.0)
	Soft.many(self, glows, Soft.look(Soft.GLOW, Color(Cosy.WARM, 0.7)), 320.0)
