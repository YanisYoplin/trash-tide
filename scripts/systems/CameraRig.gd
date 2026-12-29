class_name CameraRig
extends Node3D
## Third-person camera behind the boat (press V to switch to it and back).
##
##   right-drag  = look around the boat (keep dragging up to see the sky)
##   mouse wheel = zoom in / out (clamped)
##
## It swings around to stay behind the boat as you turn. After you look
## around, it drifts back behind you when you steer manually. It looks a little
## ahead while you sail, and shakes when you bump into trash.
## Everything is damped (eased), so motion always feels buttery. The camera is
## updated every rendered frame from the boat's *interpolated* position, so it
## stays smooth at 144 fps even though the simulation ticks at 60 Hz.
## Bigger boats push it further back (`zoom_scale`, from BoatDef.camera_zoom).

## Only a complete click on open water or the boat, never a drag or menu click.
signal orbit_clicked

@export var rig_def: CameraRigDef
@export var target: Node3D

var camera: Camera3D

## Angle around the boat chosen by right-dragging (radians, 0 = right behind).
var _look_yaw: float = 0.0
var _yaw: float = 0.0
var _pitch: float = 0.0
var _distance: float = 10.0
var _pitch_goal: float = 0.0
var _distance_goal: float = 10.0
## How far the view is tilted up from looking at the boat (radians). Only once
## the camera is as low as it goes, so it never dips under the water.
var _up: float = 0.0
var _up_goal: float = 0.0
## The boat's heading as the camera follows it (lags a little behind turns).
var _follow_heading: float = 0.0
var _focus: Vector3 = Vector3.ZERO
var _orbiting: bool = false
var _click_pending: bool = false
var _press_position := Vector2.ZERO
var _drag_motion := Vector2.ZERO
var _panel_open: bool = false
## Seconds since the last right-drag (the camera recenters after a while).
var _since_look: float = 100.0
var _shake: float = 0.0
var _shake_time: float = 0.0
## Bigger boats: every distance (and the look-at height) is multiplied by this.
var zoom_scale: float = 1.0


func _ready() -> void:
	add_to_group(&"camera_rig")
	EventBus.game_state_changed.connect(_on_state_changed)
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
	_cancel_orbit()
	if on:
		camera.make_current()
	elif camera.current:
		camera.clear_current(false)


## True while this is the camera you see through.
func is_active() -> bool:
	return is_processing()


## Jump instantly to a view: degrees around the boat (0 = behind it), degrees
## looking down (negative = up at the sky), meters away. Used at start and by
## dev tools.
func snap_to(yaw_deg: float, pitch_deg: float, distance: float) -> void:
	_look_yaw = deg_to_rad(yaw_deg)
	_since_look = 0.0
	_up_goal = 0.0
	_pitch_goal = 0.0
	_tilt(deg_to_rad(pitch_deg))
	_distance_goal = _clamp_distance(distance)
	_follow_heading = _target_heading()
	_yaw = _follow_heading + _look_yaw
	_pitch = _pitch_goal
	_up = _up_goal
	_distance = _distance_goal
	_focus = _target_focus()
	_place_camera()


## Switching here from first person: start exactly where your head was and
## glide back to the usual spot behind the boat.
func glide_from(head: Transform3D) -> void:
	_follow_heading = _target_heading()
	_focus = _target_focus()
	var offset: Vector3 = head.origin - _focus
	_distance = maxf(offset.length(), 0.5)
	_pitch = asin(clampf(offset.y / _distance, -1.0, 1.0))
	_yaw = atan2(offset.x, offset.z)
	_look_yaw = 0.0
	_since_look = 100.0
	_pitch_goal = deg_to_rad(clampf(rig_def.chase_pitch, rig_def.pitch_min, rig_def.pitch_max))
	_up_goal = 0.0
	_distance_goal = _clamp_distance(rig_def.chase_distance * zoom_scale)
	_place_camera()


## Where round the boat the camera is now (radians, 0 = behind it).
func look_yaw() -> float:
	return wrapf(_yaw - _follow_heading, -PI, PI)


## A slow cinematic orbit (the win dance): call it every frame with the
## look (radians round the boat, 0 = behind), pitch (degrees) and distance.
func show_orbit(yaw: float, pitch_deg: float, distance: float) -> void:
	_look_yaw = yaw
	_since_look = 0.0
	_pitch_goal = deg_to_rad(pitch_deg)
	_up_goal = 0.0
	_distance_goal = maxf(distance, rig_def.distance_min)


## The show is over: glide back to the usual spot behind the boat.
func end_show() -> void:
	_look_yaw = 0.0
	_since_look = 100.0
	_pitch_goal = deg_to_rad(clampf(rig_def.chase_pitch, rig_def.pitch_min, rig_def.pitch_max))
	_up_goal = 0.0
	_distance_goal = _clamp_distance(rig_def.chase_distance * zoom_scale)


## A bigger (or smaller) boat: everything moves out (or in) to match.
func set_zoom_scale(s: float) -> void:
	var next: float = maxf(s, 0.1)
	_distance_goal = clampf(_distance_goal * next / zoom_scale, rig_def.distance_min * next,
			rig_def.distance_max * next)
	zoom_scale = next


func _clamp_distance(d: float) -> float:
	return clampf(d, rig_def.distance_min * zoom_scale, rig_def.distance_max * zoom_scale)


## Shakes the camera (bumps). `amount` = how far it jumps (m), dying down fast.
## Scaled by the Screen shake setting (0 = off).
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * Settings.screen_shake)


func _cancel_orbit() -> void:
	_orbiting = false
	_click_pending = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_orbit()


func set_panel_open(open: bool) -> void:
	_panel_open = open
	_cancel_orbit()


func _on_state_changed(_previous: int, current: int) -> void:
	# A menu may consume the release of the right mouse button.
	if current != GameState.State.PLAYING:
		_cancel_orbit()


func _unhandled_input(event: InputEvent) -> void:
	if _panel_open or not GameState.is_playing() or get_tree().paused:
		return
	var button := event as InputEventMouseButton
	if event.is_action_pressed(&"camera_orbit"):
		_orbiting = true
		_click_pending = button != null and InputDefaults.right_click_unloads()
		if _click_pending:
			_press_position = button.position
			_drag_motion = Vector2.ZERO
	elif event.is_action_released(&"camera_orbit"):
		var clicked: bool = _click_pending and button != null \
				and button.position.distance_to(_press_position) < rig_def.drag_start_pixels
		_cancel_orbit()
		if clicked:
			orbit_clicked.emit()
	elif event.is_action_pressed(&"zoom_in"):
		_distance_goal = _clamp_distance(_distance_goal / rig_def.zoom_step)
	elif event.is_action_pressed(&"zoom_out"):
		_distance_goal = _clamp_distance(_distance_goal * rig_def.zoom_step)
	var motion := event as InputEventMouseMotion
	if motion != null and _orbiting:
		var by: Vector2 = motion.relative
		if _click_pending:
			# Ignore tiny jitters. Once a drag starts, even returning to the
			# starting point can't turn it back into an unload.
			_drag_motion += by
			if _drag_motion.length() < rig_def.drag_start_pixels:
				return
			_click_pending = false
			by = _drag_motion
		look_by(by * deg_to_rad(rig_def.orbit_sensitivity))


## Circles round the boat (mouse drag or controller stick, in radians).
func look_by(turn: Vector2) -> void:
	_look_yaw = wrapf(_look_yaw - turn.x, -PI, PI)
	_since_look = 0.0
	_tilt(turn.y)


## Tilts the camera by `by` radians (positive = look down more). It's one long
## movement: down from above the boat to just over the water, and from there
## the view itself tilts up at the sky.
func _tilt(by: float) -> void:
	var low: float = deg_to_rad(rig_def.pitch_min)
	var angle: float = clampf(_pitch_goal - _up_goal + by, low - deg_to_rad(rig_def.look_up_max),
			deg_to_rad(rig_def.pitch_max))
	_pitch_goal = maxf(angle, low)
	_up_goal = _pitch_goal - angle


func _process(delta: float) -> void:
	# Frame-rate independent easing: same feel at 60 or 240 fps.
	var d: CameraRigDef = rig_def
	_follow_heading = lerp_angle(_follow_heading, _target_heading(), 1.0 - exp(-d.chase_turn_sharpness * delta))
	# Keep the captain's chosen viewing angle while Autopilot steers.
	var boat := target as Boat
	var recenter: bool = boat != null and boat.at_helm and absf(boat.forward_speed()) > d.recenter_min_speed
	if not _orbiting:
		_since_look += delta
	if recenter and not _orbiting and _since_look > d.recenter_delay:
		_look_yaw = lerp_angle(_look_yaw, 0.0, 1.0 - exp(-d.recenter_sharpness * delta))
		_up_goal = lerpf(_up_goal, 0.0, 1.0 - exp(-d.recenter_sharpness * delta))
	var goal: Vector3 = _target_focus()
	if boat != null:
		goal += Vector3(boat.velocity.x, 0.0, boat.velocity.y) * d.look_ahead
	_focus = _focus.lerp(goal, 1.0 - exp(-d.follow_sharpness * delta))
	var rot_t: float = 1.0 - exp(-d.rotate_sharpness * delta)
	_yaw = lerp_angle(_yaw, _follow_heading + _look_yaw, rot_t)
	_pitch = lerpf(_pitch, _pitch_goal, rot_t)
	_up = lerpf(_up, _up_goal, rot_t)
	_distance = lerpf(_distance, _distance_goal, 1.0 - exp(-d.zoom_sharpness * delta))
	_shake *= exp(-d.shake_recover * delta)
	_shake_time += delta
	_place_camera()


func _target_focus() -> Vector3:
	var p: Vector3 = global_position
	if target != null:
		p = target.get_global_transform_interpolated().origin
	return p + Vector3(0.0, rig_def.focus_height * zoom_scale, 0.0)


func _target_heading() -> float:
	if target == null:
		return 0.0
	return LookMath.heading_of(target.get_global_transform_interpolated().basis)


func _place_camera() -> void:
	var offset := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _distance
	var t: float = _shake_time
	var jolt := Vector3(sin(t * 37.0), sin(t * 43.0 + 1.0), sin(t * 31.0 + 2.0)) * _shake
	camera.global_transform = Transform3D(Basis.IDENTITY, _focus + offset + jolt).looking_at(_focus, Vector3.UP)
	if _up > 0.0001:
		camera.global_transform.basis *= Basis(Vector3.RIGHT, _up)
