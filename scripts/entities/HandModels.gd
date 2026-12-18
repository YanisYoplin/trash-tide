class_name HandModels
extends RefCounted
## Original low-poly cartoon hands for the first-person deckhand, built from
## MeshKit pieces: a chunky palm, four two-part fingers, a thumb, a rolled-up
## sleeve cuff and a striped sailor-shirt sleeve. One finger wears a bandage
## (this is not an easy job).
##
## Hand space (before scaling): the wrist is at the origin, the fingers point
## toward -Z, the back of the hand faces +Y (palm = -Y) and the thumb sits on
## the -X side. That's a RIGHT hand; the left hand is the same model mirrored.

const SKIN := Color("efbd93")
const SKIN_DEEP := Color("e2a77c")
const SLEEVE := Color("2c4a8a")
const STRIPE := Color("f5efe0")
const BANDAGE := Color("f6e2c0")
const BANDAGE_PAD := Color("e8b9a0")

## Knuckles (hand space) of the index, middle, ring and little finger.
const KNUCKLES: Array[Vector3] = [
	Vector3(-0.028, 0.003, -0.088),
	Vector3(-0.0095, 0.005, -0.095),
	Vector3(0.0095, 0.004, -0.092),
	Vector3(0.027, 0.0, -0.084),
]
## Finger part lengths (x = near the knuckle, y = the tip part), same order.
const SEGMENTS: Array[Vector2] = [
	Vector2(0.034, 0.03),
	Vector2(0.038, 0.032),
	Vector2(0.035, 0.03),
	Vector2(0.027, 0.024),
]
const FINGER_RADIUS: float = 0.0122
const THUMB_BASE := Vector3(-0.036, -0.006, -0.03)
const THUMB_LENGTH: float = 0.05
## Where the sleeve meets the hand (the middle of the cuff).
const CUFF_CENTER := Vector3(0.0, -0.002, 0.032)
## Stripes on the sleeve (it's one unit long and gets stretched to fit).
const SLEEVE_STRIPES: int = 9
const SLEEVE_RADIUS_SHOULDER: float = 0.052
const SLEEVE_RADIUS_WRIST: float = 0.04


## The palm, wrist and rolled-up cuff (one mesh).
static func palm() -> ArrayMesh:
	var kit := MeshKit.new()
	# A squashed egg, a little wider at the knuckles.
	kit.ellipsoid(Vector3(0.0, 0.0, -0.052), Vector3(0.045, 0.02, 0.05), 4, 8, SKIN)
	# Fleshy pad under the thumb.
	kit.ellipsoid(Vector3(-0.022, -0.009, -0.03), Vector3(0.02, 0.013, 0.026), 3, 6, SKIN_DEEP)
	# Wrist.
	kit.frustum(Vector3(0.0, -0.002, 0.034), Vector3.FORWARD, 0.04, 0.025, 0.029, 7, SKIN, false, false)
	# Rolled-up sleeve cuff: two fat rings.
	kit.torus(CUFF_CENTER, Vector3.FORWARD, 0.033, 0.013, 10, 4, STRIPE)
	kit.torus(CUFF_CENTER + Vector3(0.0, 0.0, 0.017), Vector3.FORWARD, 0.035, 0.011, 10, 4, SLEEVE)
	return kit.commit()


## The part of a finger next to the knuckle (points along -Z from the origin).
static func finger_base(length: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE * FINGER_RADIUS * 1.08, 3, 6, SKIN)
	kit.frustum(Vector3.ZERO, Vector3.FORWARD, length, FINGER_RADIUS, FINGER_RADIUS * 0.96, 6, SKIN, false, false)
	return kit.commit()


## The tip part of a finger. `bandaged` adds a bandage around it.
static func finger_tip(length: float, bandaged: bool) -> ArrayMesh:
	var kit := MeshKit.new()
	var r: float = FINGER_RADIUS * 0.96
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE * r, 3, 6, SKIN)
	kit.frustum(Vector3.ZERO, Vector3.FORWARD, length, r, r * 0.92, 6, SKIN, false, false)
	kit.ellipsoid(Vector3(0.0, 0.0, -length), Vector3(r * 0.92, r * 0.88, r * 1.1), 3, 6, SKIN)
	if bandaged:
		var c := Vector3(0.0, 0.0, -length * 0.45)
		kit.frustum(c + Vector3(0.0, 0.0, 0.007), Vector3.FORWARD, 0.014, r * 1.18, r * 1.15, 6, BANDAGE)
		kit.box(c + Vector3(0.0, r * 1.12, 0.0), Vector3(r * 1.1, 0.004, 0.009), BANDAGE_PAD)
	return kit.commit()


## The thumb (points along -Z from the origin).
static func thumb() -> ArrayMesh:
	var kit := MeshKit.new()
	var r: float = FINGER_RADIUS * 1.2
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE * r * 1.05, 3, 6, SKIN_DEEP)
	kit.frustum(Vector3.ZERO, Vector3.FORWARD, THUMB_LENGTH, r, r * 0.9, 6, SKIN, false, false)
	kit.ellipsoid(Vector3(0.0, 0.0, -THUMB_LENGTH), Vector3(r * 0.92, r * 0.85, r * 1.1), 3, 6, SKIN)
	return kit.commit()


## A striped sailor-shirt sleeve, one unit long along -Z (from the shoulder at
## the origin to the wrist at z = -1). The hands script stretches it to fit.
static func sleeve() -> ArrayMesh:
	var kit := MeshKit.new()
	var step: float = 1.0 / float(SLEEVE_STRIPES)
	for i: int in SLEEVE_STRIPES:
		var z0: float = float(i) * step
		var r0: float = lerpf(SLEEVE_RADIUS_SHOULDER, SLEEVE_RADIUS_WRIST, z0)
		var r1: float = lerpf(SLEEVE_RADIUS_SHOULDER, SLEEVE_RADIUS_WRIST, z0 + step)
		var col: Color = SLEEVE if i % 2 == 0 else STRIPE
		kit.frustum(Vector3(0.0, 0.0, -z0), Vector3.FORWARD, step, r0, r1, 9, col, false, false)
	return kit.commit()
