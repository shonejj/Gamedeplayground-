class_name Figure
extends RefCounted
## A human body with joints. Say where the hips, feet and hands are and where to look, and solve()
## works out how every bone has to turn, like a real arm or leg would.
##
## Everything is in metres in the figure's own space: y up, facing -z, standing at the origin.
## Bones point straight up at rest, so a bone's turn is simply how far it moved from rest.

enum Skis { HIDDEN, WORN, CARRIED, BLADES }
enum { HIPS, SPINE, CHEST, NECK, HEAD, LEFT = 5, RIGHT = 14 }
## Counted from LEFT or RIGHT.
enum { COLLAR, ARM, FOREARM, HAND, THIGH, SHIN, FOOT, SKI, POLE }

const COUNT := 23
const PARTS: Array[String] = [
	"collar", "arm", "forearm", "hand", "thigh", "shin", "foot", "ski", "pole"
]
## A ski made so small that it passes for the blade of a skate.
const BLADE := Basis(Vector3.RIGHT * 0.25, Vector3.UP * 0.6, Vector3.BACK * 0.2)
const BLADE_HIGH := 0.071  # how high skates lift the boots
const NOWHERE := Basis(Vector3.RIGHT * 0.0001, Vector3.UP * 0.0001, Vector3.BACK * 0.0001)

static var rest: Array[Vector3] = []  # where each bone's joint is when standing still
static var _parents: Array[int] = []
static var _limbs: Array[Limb] = []  # left arm, left leg, right arm, right leg
static var _fists: Array[Basis] = []

var hips := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.93, 0.0))
## How the back bends: x leaning forward, y turning left, z leaning left. In radians.
var bend := Vector3.ZERO
var look := Basis.IDENTITY
## The middle of each boot's sole, left then right.
var feet: Array[Transform3D] = [Transform3D(), Transform3D()]
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Which way the poles point down from each hand.
var poles: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
## Which way knees and elbows stick out. Zero lets the body decide.
var knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var skis := Skis.WORN
var has_poles := true
## The answer: where every bone is now.
var bones: Array[Transform3D] = []

var _skeleton: Skeleton3D
var _slots: PackedInt32Array = []


class Limb:
	var upper: float
	var lower: float
	var upper_rest: Basis
	var lower_rest: Basis

	func _init(a: Vector3, b: Vector3, c: Vector3) -> void:
		upper = a.distance_to(b)
		lower = b.distance_to(c)
		var line := (c - a).normalized()
		var out := (b - a) - line * (b - a).dot(line)
		upper_rest = Figure.frame(b - a, out).transposed()
		lower_rest = Figure.frame(c - b, out).transposed()


func _init() -> void:
	if rest.is_empty():
		var scene := (load("res://mountain/world/people.glb") as PackedScene).instantiate()
		_learn(scene.find_children("*", "Skeleton3D", true, false)[0])
		scene.free()
	bones.resize(COUNT)
	bones.fill(Transform3D.IDENTITY)


static func names() -> Array[String]:
	var out: Array[String] = ["hips", "spine", "chest", "neck", "head"]
	for side: String in ["l", "r"]:
		for part in PARTS:
			out.append("%s_%s" % [part, side])
	return out


static func _learn(skeleton: Skeleton3D) -> void:
	var all := names()
	for id in all:
		var i := skeleton.find_bone(id)
		rest.append(skeleton.get_bone_global_rest(i).origin)
		var parent := skeleton.get_bone_parent(i)
		_parents.append(-1 if parent < 0 else all.find(skeleton.get_bone_name(parent)))
	for s: int in [LEFT, RIGHT]:
		_limbs.append(Limb.new(rest[s + ARM], rest[s + FOREARM], rest[s + HAND]))
		_limbs.append(Limb.new(rest[s + THIGH], rest[s + SHIN], rest[s + FOOT]))
		_fists.append(frame(Vector3.DOWN, rest[s + HAND] - rest[s + FOREARM]).transposed())


## Axes with y along a direction and z leaning towards a hint.
static func frame(along: Vector3, hint: Vector3) -> Basis:
	var y := along.normalized()
	var x := y.cross(hint)
	if x.length_squared() < 0.000001:
		x = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## Drive this skeleton from now on.
func wear(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for id in names():
		_slots.append(skeleton.find_bone(id))


func solve() -> void:
	solve_trunk()
	solve_limbs()


## Hips to head. Afterwards bones[CHEST] tells where the shoulders are, for placing the hands.
func solve_trunk() -> void:
	var low := hips.basis * Basis.from_euler(Vector3(-bend.x, bend.y, bend.z) * 0.45)
	var high := low * Basis.from_euler(Vector3(-bend.x, bend.y, bend.z) * 0.55)
	bones[HIPS] = hips
	bones[SPINE] = Transform3D(low, hips * (rest[SPINE] - rest[HIPS]))
	bones[CHEST] = Transform3D(high, bones[SPINE] * (rest[CHEST] - rest[SPINE]))
	var neck := high.slerp(look, 0.45)
	bones[NECK] = Transform3D(neck, bones[CHEST] * (rest[NECK] - rest[CHEST]))
	bones[HEAD] = Transform3D(look, bones[NECK] * (rest[HEAD] - rest[NECK]))


func solve_limbs() -> void:
	for i in 2:
		_solve_leg(i, LEFT if i == 0 else RIGHT)
		_solve_arm(i, LEFT if i == 0 else RIGHT)


## The point between the shoulders, with axes halfway between hips and chest. Hands start here.
func shoulders() -> Transform3D:
	var middle := (rest[LEFT + ARM] + rest[RIGHT + ARM]) * 0.5
	return Transform3D(
		hips.basis.slerp(bones[CHEST].basis, 0.6), bones[CHEST] * (middle - rest[CHEST])
	)


func _solve_leg(i: int, s: int) -> void:
	var joint := hips * (rest[s + THIGH] - rest[HIPS])
	var foot := feet[i]
	var sole := rest[s + FOOT] - rest[s + SKI]
	var hint := knees[i]
	if hint == Vector3.ZERO:
		var side := -1.0 if i == 0 else 1.0
		hint = -foot.basis.z - hips.basis.z * 0.6 + hips.basis.x * side * 0.12
	var ankle := _reach(i * 2 + 1, s + THIGH, joint, foot * sole, hint)
	bones[s + FOOT] = Transform3D(foot.basis, ankle)
	var under := ankle - foot.basis * sole
	match skis:
		Skis.WORN:
			bones[s + SKI] = Transform3D(foot.basis, under)
		Skis.HIDDEN:
			bones[s + SKI] = Transform3D(NOWHERE, under)
		Skis.BLADES:
			var down := foot.basis.y * BLADE_HIGH
			bones[s + SKI] = Transform3D(foot.basis * BLADE, under - down)
		Skis.CARRIED:
			# Upright on the backpack, crossed a little.
			var side := -1.0 if i == 0 else 1.0
			var turn := Basis(Vector3.BACK, side * 0.13) * Basis(Vector3.RIGHT, PI * 0.5)
			bones[s + SKI] = (
				bones[CHEST] * Transform3D(turn, Vector3(side * 0.075, 0.16, 0.315 + side * 0.012))
			)


## The middle of a boot's sole as it is drawn, for whatever is under it.
func sole(i: int) -> Transform3D:
	var s := LEFT if i == 0 else RIGHT
	var foot := bones[s + FOOT]
	return Transform3D(foot.basis, foot.origin - foot.basis * (rest[s + FOOT] - rest[s + SKI]))


## From the wrist to the middle of the fist, as the hand is turned now.
func fist(i: int) -> Vector3:
	var s := LEFT if i == 0 else RIGHT
	return (bones[s + POLE].origin - bones[s + HAND].origin).limit_length(0.14)


## Which way a joint bends for a limb that points along this line. It changes softly wherever the
## limb goes, but for the one direction that it never takes. usual: the bend in the opposite one.
static func easy_bend(line: Vector3, never: Vector3, usual: Vector3) -> Vector3:
	return usual * (1.0 - line.dot(never)) + (never - line) * line.dot(usual)


## Where an elbow goes by itself when that hand is there: down and out in front of the body, back
## beside it, out to the side above the head.
func easy_elbow(i: int, hand: Vector3) -> Vector3:
	var side := -1.0 if i == 0 else 1.0
	var turn := bones[CHEST].basis
	var joint := shoulder(i, hand)
	var line := (turn.transposed() * (hand - joint)).normalized()
	var never := Vector3(-0.497 * side, 0.348, 0.795)
	var usual := Vector3(0.395 * side, -0.536, 0.488)
	return (turn * easy_bend(line, never, usual)).normalized()


## Where the upper arm starts when that hand is there.
func shoulder(i: int, hand: Vector3) -> Vector3:
	var s := LEFT if i == 0 else RIGHT
	return _collar(i, s, hand) * (rest[s + ARM] - rest[s + COLLAR])


## The shoulder goes along when the hand reaches up.
func _collar(i: int, s: int, hand: Vector3) -> Transform3D:
	var side := -1.0 if i == 0 else 1.0
	var chest := bones[CHEST]
	var shoulder := chest * (rest[s + ARM] - rest[CHEST])
	var lifted := clampf((hand - shoulder).dot(chest.basis.y) / 0.45, 0.0, 1.0)
	var turn := chest.basis * Basis(Vector3.BACK, side * lifted * 0.42)
	return Transform3D(turn, chest * (rest[s + COLLAR] - rest[CHEST]))


func _solve_arm(i: int, s: int) -> void:
	var chest := bones[CHEST]
	bones[s + COLLAR] = _collar(i, s, hands[i])
	var joint := bones[s + COLLAR] * (rest[s + ARM] - rest[s + COLLAR])
	var hint := elbows[i]
	if hint == Vector3.ZERO:
		hint = easy_elbow(i, hands[i])
	var wrist := _reach(i * 2, s + ARM, joint, hands[i], hint)
	var along := wrist - bones[s + FOREARM].origin
	var grip := frame(_grip(poles[i], along, chest.basis.x), along) * _fists[i]
	bones[s + HAND] = Transform3D(grip, wrist)
	var fist := wrist + grip * (rest[s + POLE] - rest[s + HAND])
	var pole := frame(poles[i], along) * _fists[i] if has_poles else NOWHERE
	bones[s + POLE] = Transform3D(pole, fist)


## A fist cannot turn so far that a stick in it lies along the arm; then the stick tips in the fist.
## right: of the chest. Going over the arm the stick never makes the hand flip round.
static func _grip(stick: Vector3, along: Vector3, right: Vector3) -> Vector3:
	var arm := along.normalized()
	var pole := stick.normalized()
	var same := pole.dot(arm)
	# How a stick lies in the hand of a relaxed arm: back when it hangs, down when it points ahead.
	var usual := arm.cross(right) + Vector3(0.0, -0.25, 0.0)
	usual = (usual - arm * usual.dot(arm)).normalized()
	var aside := pole - arm * same + usual * lerpf(0.2, 1.4, smoothstep(0.45, 0.9, absf(same)))
	return arm * clampf(same, -0.7, 0.7) + aside.normalized() * 0.75


## Turn an upper and a lower bone so that their end meets a goal. Returns where it got to.
func _reach(which: int, bone: int, from: Vector3, goal: Vector3, hint: Vector3) -> Vector3:
	var limb := _limbs[which]
	var line := goal - from
	var far := clampf(
		line.length(), absf(limb.upper - limb.lower) + 0.03, (limb.upper + limb.lower) * 0.998
	)
	line = line.normalized()
	var out := (hint - line * hint.dot(line)).normalized()
	var along := (limb.upper * limb.upper + far * far - limb.lower * limb.lower) / (2.0 * far)
	var aside := sqrt(maxf(limb.upper * limb.upper - along * along, 0.0))
	var middle := from + line * along + out * aside
	var end := from + line * far
	bones[bone] = Transform3D(frame(middle - from, out) * limb.upper_rest, from)
	bones[bone + 1] = Transform3D(frame(end - middle, out) * limb.lower_rest, middle)
	return end


## Mix in another pose, 0 to 1. Joints turn from one to the other, so no bone gets shorter.
func blend(other: Array[Transform3D], much: float) -> void:
	for i in COUNT:
		if minf(bones[i].basis.x.length_squared(), other[i].basis.x.length_squared()) < 0.01:
			continue
		var mixed := bones[i].interpolate_with(other[i], much)
		var parent := _parents[i]
		var is_ski := i == LEFT + SKI or i == RIGHT + SKI
		if parent >= 0 and not (is_ski and skis == Skis.CARRIED):
			mixed.origin = bones[parent] * (rest[i] - rest[parent])
		bones[i] = mixed


## Hand the pose to the skeleton.
func show() -> void:
	for i in COUNT:
		var parent := _parents[i]
		var here := bones[i] if parent < 0 else bones[parent].affine_inverse() * bones[i]
		_skeleton.set_bone_pose(_slots[i], here)


## Rows of a texture for the crowd: three texels for each bone, how far it moved from rest.
func write_row(data: PackedFloat32Array) -> void:
	for i in COUNT:
		var moved := bones[i] * Transform3D(Basis.IDENTITY, -rest[i])
		for row in 3:
			var b := moved.basis
			data.append_array([b.x[row], b.y[row], b.z[row], moved.origin[row]])
