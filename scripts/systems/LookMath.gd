class_name LookMath
extends RefCounted
## Small math helpers for the first-person view. They live on their own so
## the headless tests can check them.
##
## Directions use Godot's camera convention: +X right, +Y up, -Z ahead.
## Yaw is a turn around +Y (positive = turn LEFT), pitch tips the view up
## (positive) or down (negative). Both are in radians.


## The yaw/pitch that point the view along `dir` (in the "level" frame).
static func angles_toward(dir: Vector3) -> Vector2:
	var d: Vector3 = dir.normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))


## The view direction for a yaw/pitch (the opposite of angles_toward).
static func direction(yaw: float, pitch: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD


## Compass heading of a boat's basis (0 = bow toward -Z, positive = turned left).
static func heading_of(b: Basis) -> float:
	var f: Vector3 = -b.z
	return atan2(-f.x, -f.z)


## The boat's pitch + roll with its heading taken out, as a rotation.
static func tilt_of(b: Basis) -> Quaternion:
	var h := Basis(Vector3.UP, heading_of(b))
	return Quaternion((h.inverse() * b).orthonormalized())


## Half-size of a box (half extents `half`, turned by `rot`) measured along `axis`.
static func extent_along(rot: Basis, half: Vector3, axis: Vector3) -> float:
	return absf(axis.dot(rot.x)) * half.x + absf(axis.dot(rot.y)) * half.y + absf(axis.dot(rot.z)) * half.z


## A rotation whose -Z points along `forward`, keeping +Y as close to `up` as
## possible (falls back to another up when the two are parallel).
static func basis_facing(forward: Vector3, up: Vector3) -> Basis:
	var z: Vector3 = -forward.normalized()
	var y: Vector3 = up - z * up.dot(z)
	if y.length_squared() < 1e-6:
		y = Vector3.BACK - z * Vector3.BACK.dot(z)
		if y.length_squared() < 1e-6:
			y = Vector3.RIGHT - z * Vector3.RIGHT.dot(z)
	y = y.normalized()
	return Basis(y.cross(z), y, z)
