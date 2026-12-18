class_name CameraRig
extends Node3D
## Third-person orbit camera that smoothly follows the boat.
##
##   right-drag  = orbit around the boat
##   mouse wheel = zoom in / out (clamped)
## Everything is damped (eased), so motion always feels buttery. The camera is
## updated every rendered frame from the boat's *interpolated* position, so it
## stays smooth at 144 fps even though the simulation ticks at 60 Hz.

@export var rig_def: CameraRigDef
@export var target: Node3D

var camera: Camera3D

var _yaw: float = 0.0
var _pitch: float = 0.0
var _distance: float = 10.0
var _yaw_goal: float = 0.0
var _pitch_goal: float = 0.0
var _distance_goal: float = 10.0
var _focus: Vector3 = Vector3.ZERO
var _orbiting: bool = false


func _ready() -> void:
	add_to_group(&"camera_rig")
	if rig_def == null:
		rig_def = CameraRigDef.new()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = rig_def.fov_degrees
	camera.near = 0.1
	camera.far = 8000.0
	add_child(camera)
	camera.make_current()
	snap_to(rig_def.yaw_default, rig_def.pitch_default, rig_def.distance_default)


## Turns this camera on (it becomes the one you see through and listens to
## the mouse) or off (it stops moving, so another camera can take over).
func set_active(on: bool) -> void:
	set_process(on)
	set_process_unhandled_input(on)
	_orbiting = false
	if on:
		camera.make_current()
	elif camera.current:
		camera.clear_current(false)


## Jump instantly to a view (degrees, degrees, meters). Used at start and by dev tools.
func snap_to(yaw_deg: float, pitch_deg: float, distance: float) -> void:
	_yaw_goal = deg_to_rad(yaw_deg)
	_pitch_goal = deg_to_rad(clampf(pitch_deg, rig_def.pitch_min, rig_def.pitch_max))
	_distance_goal = clampf(distance, rig_def.distance_min, rig_def.distance_max)
	_yaw = _yaw_goal
	_pitch = _pitch_goal
	_distance = _distance_goal
	_focus = _target_focus()
	_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		_orbiting = false
		return
	if event.is_action_pressed(&"camera_orbit"):
		_orbiting = true
	elif event.is_action_released(&"camera_orbit"):
		_orbiting = false
	elif event.is_action_pressed(&"zoom_in"):
		_distance_goal = clampf(_distance_goal / rig_def.zoom_step, rig_def.distance_min, rig_def.distance_max)
	elif event.is_action_pressed(&"zoom_out"):
		_distance_goal = clampf(_distance_goal * rig_def.zoom_step, rig_def.distance_min, rig_def.distance_max)
	var motion := event as InputEventMouseMotion
	if motion != null and _orbiting:
		var sens: float = deg_to_rad(rig_def.orbit_sensitivity)
		_yaw_goal -= motion.relative.x * sens
		_pitch_goal = clampf(_pitch_goal + motion.relative.y * sens,
				deg_to_rad(rig_def.pitch_min), deg_to_rad(rig_def.pitch_max))


func _process(delta: float) -> void:
	# Frame-rate independent easing: same feel at 60 or 240 fps.
	_focus = _focus.lerp(_target_focus(), 1.0 - exp(-rig_def.follow_sharpness * delta))
	var rot_t: float = 1.0 - exp(-rig_def.rotate_sharpness * delta)
	_yaw = lerp_angle(_yaw, _yaw_goal, rot_t)
	_pitch = lerpf(_pitch, _pitch_goal, rot_t)
	_distance = lerpf(_distance, _distance_goal, 1.0 - exp(-rig_def.zoom_sharpness * delta))
	_place_camera()


func _target_focus() -> Vector3:
	var p: Vector3 = global_position
	if target != null:
		p = target.get_global_transform_interpolated().origin
	return p + Vector3(0.0, rig_def.focus_height, 0.0)


func _place_camera() -> void:
	var offset := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _distance
	camera.global_transform = Transform3D(Basis.IDENTITY, _focus + offset).looking_at(_focus, Vector3.UP)
