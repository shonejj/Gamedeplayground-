class_name CameraRig
extends Node3D
## Orthographic pixel-art camera.
##
## The camera only ever sits on whole game pixels, so the art never shimmers. The part of the
## movement smaller than a pixel is kept in [member subpixel], and main.gd slides the finished
## picture by that amount to keep scrolling smooth.

signal zone_changed(zone: CameraZone)

const PIXELS_PER_UNIT := 32.0
const DISTANCE := 60.0

static var now: CameraRig  # the one in the running level

@export var target: Node3D
@export var follow_speed := 7.0
@export var turn_speed := 6.0
@export var look_height := 0.8

var yaw := 45.0
var pitch := 30.0
var view_lines := 360
var subpixel := Vector2.ZERO
var zone: CameraZone

var _zones: Array[CameraZone] = []
var _yaw_offset := 0.0
var _focus := Vector3.ZERO
var _shake := 0.0

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	# Move after the player, and before sprites line themselves up with the camera.
	process_priority = 10
	now = self
	Game.shaken.connect(add_shake)
	snap_to_target()


func _process(delta: float) -> void:
	if zone and zone.can_rotate:
		var turn := int(Input.is_action_just_pressed("camera_right"))
		turn -= int(Input.is_action_just_pressed("camera_left"))
		_yaw_offset += turn * 45.0
	var goal_yaw := (zone.yaw if zone else 45.0) + _yaw_offset
	var goal_pitch := zone.pitch if zone else 30.0
	var turn_weight := 1.0 - exp(-turn_speed * delta)
	yaw = _approach_angle(yaw, goal_yaw, turn_weight)
	pitch = _approach_angle(pitch, goal_pitch, turn_weight)
	if target:
		var goal := target.global_position + Vector3.UP * look_height
		_focus = _focus.lerp(goal, 1.0 - exp(-follow_speed * delta))
	_shake = move_toward(_shake, 0.0, delta * 2.2)
	_place_camera()


func snap_to_target() -> void:
	if target:
		_focus = target.global_position + Vector3.UP * look_height
	if zone:
		yaw = zone.yaw + _yaw_offset
		pitch = zone.pitch
	if is_node_ready():
		_place_camera()


## Turn joystick or key input into a direction on the ground, relative to the view.
func to_ground(input: Vector2) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(input.x, 0, input.y)


func add_shake(amount: float) -> void:
	_shake = minf(_shake + amount, 1.0)


func enter_zone(new_zone: CameraZone) -> void:
	_zones.erase(new_zone)
	_zones.append(new_zone)
	_use_zone(new_zone)


func exit_zone(old_zone: CameraZone) -> void:
	_zones.erase(old_zone)
	# Outside every zone, keep the last view instead of jumping back to a default.
	if old_zone == zone and not _zones.is_empty():
		_use_zone(_zones.back())


func _use_zone(new_zone: CameraZone) -> void:
	if new_zone == zone:
		return
	zone = new_zone
	view_lines = zone.view_lines
	_yaw_offset = 0.0
	# Take the short way round.
	yaw = zone.yaw + wrapf(yaw - zone.yaw, -180.0, 180.0)
	zone_changed.emit(zone)


func _approach_angle(from: float, to: float, weight: float) -> float:
	# Finish the last fraction of a degree at once, so the pixel grid settles.
	return to if absf(to - from) < 0.15 else lerpf(from, to, weight)


func _place_camera() -> void:
	var view := Basis.from_euler(Vector3(deg_to_rad(-pitch), deg_to_rad(yaw), 0))
	var local := view.inverse() * _focus
	var pixels := Vector2(local.x, local.y) * PIXELS_PER_UNIT
	var snapped_pixels := pixels.round()
	subpixel = pixels - snapped_pixels
	var kick := _shake * _shake * 7.0
	snapped_pixels += Vector2(randf_range(-kick, kick), randf_range(-kick, kick)).round()
	local = Vector3(
		snapped_pixels.x / PIXELS_PER_UNIT, snapped_pixels.y / PIXELS_PER_UNIT, local.z + DISTANCE
	)
	camera.global_transform = Transform3D(view, view * local)
	camera.size = get_viewport().get_visible_rect().size.y / PIXELS_PER_UNIT
