class_name CameraRigDef
extends Resource
## Third-person orbit camera tuning. Lives in res://data/camera_rig.tres.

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
## Starting compass angle of the camera around the boat (degrees).
@export_range(-180.0, 180.0, 0.5) var yaw_default: float = 0.0
## Degrees of rotation per pixel of right-drag.
@export_range(0.01, 2.0, 0.01) var orbit_sensitivity: float = 0.25

@export_group("Smoothing (higher = snappier)")
@export_range(0.5, 40.0, 0.1) var follow_sharpness: float = 6.0
@export_range(0.5, 40.0, 0.1) var rotate_sharpness: float = 14.0
@export_range(0.5, 40.0, 0.1) var zoom_sharpness: float = 9.0

@export_group("Framing")
## The camera looks at this height above the boat's origin (m).
@export var focus_height: float = 0.7
