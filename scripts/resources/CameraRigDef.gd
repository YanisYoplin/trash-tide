class_name CameraRigDef
extends Resource
## Third-person camera tuning (the camera behind the boat, V switches).
## Lives in res://data/camera_rig.tres.

@export_range(20.0, 100.0, 0.5) var fov_degrees: float = 52.0

@export_group("Distance (zoom)")
@export var distance_default: float = 12.0
@export var distance_min: float = 5.0
@export var distance_max: float = 45.0
## Each wheel notch multiplies/divides the distance by this.
@export_range(1.01, 2.0, 0.01) var zoom_step: float = 1.12

@export_group("Angles")
## Degrees the camera looks down. 50 = classic three-quarter view.
@export_range(1.0, 89.0, 0.5) var pitch_default: float = 50.0
@export_range(1.0, 89.0, 0.5) var pitch_min: float = 8.0
@export_range(1.0, 89.0, 0.5) var pitch_max: float = 82.0
## Keep dragging once the camera is as low as it goes and it tilts up at the
## sky instead, by up to this many degrees (to see tornadoes and whales).
@export_range(0.0, 80.0, 0.5) var look_up_max: float = 60.0
## Starting angle of the camera around the boat (degrees, 0 = right behind it).
@export_range(-180.0, 180.0, 0.5) var yaw_default: float = 0.0
## Small hand movements during a click shouldn't start rotating the camera.
@export_range(1.0, 20.0, 1.0) var drag_start_pixels: float = 5.0
## Degrees of rotation per pixel of right-drag.
@export_range(0.01, 2.0, 0.01) var orbit_sensitivity: float = 0.25

@export_group("Smoothing (higher = snappier)")
@export_range(0.5, 40.0, 0.1) var follow_sharpness: float = 6.0
@export_range(0.5, 40.0, 0.1) var rotate_sharpness: float = 14.0
@export_range(0.5, 40.0, 0.1) var zoom_sharpness: float = 9.0

@export_group("Framing")
## The camera looks at this height above the boat's origin (m).
@export var focus_height: float = 0.7

@export_group("Following the boat")
## Where the camera settles behind the boat when you switch to it with V.
@export_range(1.0, 89.0, 0.5) var chase_pitch: float = 24.0
@export var chase_distance: float = 9.0
## How quickly the camera swings around to stay behind the boat as it turns.
@export_range(0.1, 20.0, 0.1) var chase_turn_sharpness: float = 2.2
## After you drag to look around, the camera waits this long (s) once the
## boat is moving before it drifts back behind the boat...
@export_range(0.0, 10.0, 0.1) var recenter_delay: float = 1.5
## ...and drifts back this quickly.
@export_range(0.1, 10.0, 0.1) var recenter_sharpness: float = 1.2
## The boat counts as moving above this speed (m/s).
@export_range(0.0, 2.0, 0.01) var recenter_min_speed: float = 0.3
## Looks a little ahead of the boat while sailing: this many seconds of travel.
@export_range(0.0, 3.0, 0.05) var look_ahead: float = 0.6
## How quickly a bump's camera shake dies down.
@export_range(0.5, 30.0, 0.5) var shake_recover: float = 7.0
