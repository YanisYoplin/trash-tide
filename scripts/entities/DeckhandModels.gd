class_name DeckhandModels
extends RefCounted
## The Deckhand's body parts (spec section 14.5): an original chibi sailor
## with a big round head, huge eyes, a blue-and-white striped shirt (the
## same sleeves you see in first person), a red neckerchief, navy shorts and
## an orange beanie with a pom-pom. Built from MeshKit shapes.
##
## Arms and legs are "rubber hoses": a tube 1 m long that Deckhand stretches
## to whatever length it needs (cartoon style, no elbows or knees).
## Faces are separate little meshes that Deckhand swaps to change expression.
## Sizes in meters; +Y up, the face looks toward -Z.

const SKIN := Color("efbd93")
const SKIN_DEEP := Color("e2a77c")
const CHEEK := Color("f59a8c")
const SHIRT_BLUE := Color("2c4a8a")
const SHIRT_WHITE := Color("f5efe0")
const SHORTS := Color("1f2d55")
const SCARF := Color("d8392e")
const SCARF_DARK := Color("b02a23")
const BEANIE := Color("f08a2a")
const BEANIE_DARK := Color("d46f17")
const POMPOM := Color("fff4dc")
const HAIR := Color("7a4a26")
const SHOE := Color("8f3d26")
const SOLE := Color("f3e7cf")
const SOCK := Color("f8f4ea")
const EYE_WHITE := Color("fbfbf6")
const PUPIL := Color("2a2140")
const IRIS := Color("3d6fb8")
const INK := Color("3a2520")
const MOUTH := Color("7a2830")
const TONGUE := Color("f07a7a")
const SWEAT := Color("8fd3ff")

## Where the joints sit, in the Deckhand's own space (feet on the deck at y = 0).
const HIP_HEIGHT: float = 0.40
## From the hips up to the neck.
const NECK: float = 0.36
## Shoulders, from the hips (x = sideways).
const SHOULDER := Vector3(0.19, 0.29, 0.0)
## Hip joints for the legs (in Deckhand space).
const HIP_JOINT := Vector3(0.085, 0.36, 0.0)
## The center of the head ball, above the neck, and its size.
const HEAD_CENTER := Vector3(0.0, 0.24, 0.0)
const HEAD_RADII := Vector3(0.25, 0.23, 0.235)
## How long a relaxed arm is, shoulder to fist center.
const ARM_REST: float = 0.34
const LEG_REST: float = 0.28
const ANKLE_HEIGHT: float = 0.075

const SHIRT_BANDS: int = 9


## The shirt, shorts and neckerchief. Origin = hips.
static func torso() -> ArrayMesh:
	var kit := MeshKit.new()
	# Shorts.
	var shorts := PackedVector2Array([Vector2(0.15, -0.09), Vector2(0.165, -0.04), Vector2(0.168, 0.02)])
	kit.lathe(Vector3.ZERO, Vector3.UP, shorts, 12, PackedColorArray([SHORTS, SHORTS]), true, false)
	# The striped shirt: a round little barrel, narrower at the shoulders.
	var prof := PackedVector2Array()
	var cols := PackedColorArray()
	for i: int in SHIRT_BANDS + 1:
		var u: float = float(i) / float(SHIRT_BANDS)
		var y: float = lerpf(0.0, 0.34, u)
		var r: float = 0.172 + 0.012 * sin(u * PI * 0.9) - 0.09 * pow(u, 5.0)
		prof.append(Vector2(r, y))
		if i < SHIRT_BANDS:
			cols.append(SHIRT_BLUE if i % 2 == 0 else SHIRT_WHITE)
	prof.append(Vector2(0.05, 0.37))
	cols.append(SHIRT_WHITE)
	kit.lathe(Vector3.ZERO, Vector3.UP, prof, 12, cols, false, true)
	# A belt line between shirt and shorts.
	kit.torus(Vector3(0.0, 0.01, 0.0), Vector3.UP, 0.17, 0.014, 12, 4, SHORTS)
	# Neckerchief: a red band, a knot in front and two little tails.
	kit.torus(Vector3(0.0, 0.335, 0.0), Vector3.UP, 0.085, 0.028, 10, 5, SCARF)
	kit.ellipsoid(Vector3(0.0, 0.31, -0.105), Vector3(0.04, 0.035, 0.03), 4, 7, SCARF_DARK)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 0.012, 0.3, -0.12)
		var b := Vector3(s * 0.07, 0.2, -0.16)
		var c := Vector3(s * 0.025, 0.19, -0.165)
		kit.tri(a, b, c, SCARF, Vector3(0.0, 0.3, -1.0))
		kit.tri(a, b, c, SCARF_DARK, Vector3(0.0, -0.3, 1.0))
	return kit.commit()


## The head: skin, ears, nose, hair and the beanie. Origin = the neck.
## (Eyes and mouths are separate: see face_part().)
static func head() -> ArrayMesh:
	var kit := MeshKit.new()
	var c: Vector3 = HEAD_CENTER
	kit.bar(Vector3(0.0, -0.02, 0.0), Vector3(0.0, 0.06, 0.0), 0.07, SKIN_DEEP)
	kit.ellipsoid(c, HEAD_RADII, 9, 14, SKIN)
	for s: float in [-1.0, 1.0]:
		kit.ellipsoid(c + Vector3(s * 0.245, -0.02, 0.01), Vector3(0.04, 0.06, 0.035), 4, 7, SKIN_DEEP)
		# Hair peeking out under the beanie, at the sides and the back.
		kit.ellipsoid(c + Vector3(s * 0.2, 0.06, 0.08), Vector3(0.07, 0.08, 0.1), 4, 7, HAIR,
				Basis(Vector3.FORWARD, s * 0.4))
	kit.ellipsoid(c + Vector3(0.0, 0.02, 0.16), Vector3(0.2, 0.13, 0.1), 4, 9, HAIR)
	for x: float in [-0.11, 0.0, 0.1]:
		kit.ellipsoid(c + Vector3(x, 0.125, -0.17), Vector3(0.07, 0.045, 0.05), 4, 7, HAIR,
				Basis(Vector3.FORWARD, x * 3.0))
	# A button nose.
	kit.ellipsoid(c + Vector3(0.0, -0.065, -0.23), Vector3(0.03, 0.025, 0.025), 4, 7, SKIN_DEEP)
	# The beanie: a knit dome, a folded cuff (ribbed), and a pom-pom.
	var dome := PackedVector2Array([Vector2(0.262, 0.0), Vector2(0.256, 0.05), Vector2(0.236, 0.1),
			Vector2(0.2, 0.15), Vector2(0.145, 0.19), Vector2(0.07, 0.215), Vector2(0.0, 0.222)])
	var stripes := PackedColorArray([BEANIE, BEANIE, BEANIE_DARK, BEANIE, BEANIE, BEANIE])
	kit.lathe(c + Vector3(0.0, 0.1, 0.012), Vector3.UP, dome, 14, stripes, false, false)
	var ribs := func(i: int, _j: int) -> Color:
		return BEANIE_DARK if i % 2 == 0 else BEANIE
	kit.torus_painted(c + Vector3(0.0, 0.13, 0.012), (Vector3.UP + Vector3.BACK * 0.12).normalized(), 0.246, 0.038, 16, 5, ribs)
	kit.ellipsoid(c + Vector3(0.0, 0.33, 0.03), Vector3(0.07, 0.065, 0.07), 5, 8, POMPOM, Basis.IDENTITY, 0.12, 4)
	return kit.commit()


## A rubber-hose arm, 1 m long from the shoulder (origin) down -Y: a short
## striped sleeve, then a skinny skin-colored arm.
static func arm() -> ArrayMesh:
	var kit := MeshKit.new()
	var prof := PackedVector2Array()
	var cols := PackedColorArray()
	for i: int in 5:
		prof.append(Vector2(0.052 - float(i) * 0.002, float(i) * 0.08))
	for i: int in 4:
		cols.append(SHIRT_BLUE if i % 2 == 0 else SHIRT_WHITE)
	kit.lathe(Vector3.ZERO, Vector3.DOWN, prof, 8, cols, true, true)
	kit.frustum(Vector3(0.0, -0.3, 0.0), Vector3.DOWN, 0.7, 0.036, 0.034, 7, SKIN)
	return kit.commit()


## A mitten fist with a navy cuff. Origin = the wrist; the fist points -Y.
static func hand() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.torus(Vector3(0.0, 0.0, 0.0), Vector3.UP, 0.04, 0.016, 8, 4, SHIRT_BLUE)
	kit.ellipsoid(Vector3(0.0, -0.06, 0.0), Vector3(0.058, 0.062, 0.05), 5, 8, SKIN)
	kit.ellipsoid(Vector3(0.0, -0.035, -0.045), Vector3(0.022, 0.03, 0.02), 3, 6, SKIN_DEEP)
	return kit.commit()


## A rubber-hose leg, 1 m long from the hip down -Y: navy shorts leg,
## skinny leg, white sock.
static func leg() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3.ZERO, Vector3.DOWN, 0.32, 0.068, 0.062, 8, SHORTS)
	kit.frustum(Vector3(0.0, -0.32, 0.0), Vector3.DOWN, 0.45, 0.038, 0.036, 7, SKIN)
	kit.frustum(Vector3(0.0, -0.77, 0.0), Vector3.DOWN, 0.23, 0.04, 0.042, 7, SOCK)
	return kit.commit()


## A chunky boot. Origin = the ankle; the toe points -Z.
static func shoe() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3(0.0, -0.03, -0.035), Vector3(0.062, 0.05, 0.1), 5, 9, SHOE)
	kit.box(Vector3(0.0, -0.068, -0.035), Vector3(0.11, 0.022, 0.19), SOLE)
	return kit.commit()


## One face piece, placed on the front of the head (origin = the neck):
##   eyes_open, eyes_closed, eyes_happy, eyes_wide, brows_worried
##   mouth_smile, mouth_grin, mouth_worry, mouth_o, cheeks, sweat
static func face_part(part: StringName) -> ArrayMesh:
	var kit := MeshKit.new()
	match part:
		&"eyes_open":
			for s: float in [-1.0, 1.0]:
				_on_face(kit, s * 0.095, -0.005, Vector3(0.062, 0.075, 0.014), EYE_WHITE, 0.0)
				_on_face(kit, s * 0.09, -0.015, Vector3(0.045, 0.057, 0.012), IRIS, 0.006)
				_on_face(kit, s * 0.09, -0.02, Vector3(0.03, 0.04, 0.01), PUPIL, 0.011)
				_on_face(kit, s * 0.075, 0.012, Vector3(0.016, 0.018, 0.006), EYE_WHITE, 0.016)
				_on_face(kit, s * 0.105, -0.04, Vector3(0.008, 0.009, 0.004), EYE_WHITE, 0.016)
				_arc(kit, s * 0.095, 0.087, 0.05, 0.3, 0.008, INK, s * 0.12)
		&"eyes_closed":
			for s: float in [-1.0, 1.0]:
				_arc(kit, s * 0.095, -0.015, 0.05, -0.5, 0.009, INK, 0.0)
				_arc(kit, s * 0.095, 0.085, 0.05, 0.3, 0.008, INK, s * 0.12)
		&"eyes_happy":
			for s: float in [-1.0, 1.0]:
				_arc(kit, s * 0.095, -0.015, 0.055, 0.95, 0.013, INK, 0.0)
				_arc(kit, s * 0.095, 0.085, 0.05, 0.4, 0.008, INK, s * 0.05)
		&"eyes_wide":
			for s: float in [-1.0, 1.0]:
				_on_face(kit, s * 0.1, 0.0, Vector3(0.075, 0.088, 0.015), EYE_WHITE, 0.0)
				_on_face(kit, s * 0.095, -0.005, Vector3(0.02, 0.024, 0.008), PUPIL, 0.012)
		&"brows_worried":
			for s: float in [-1.0, 1.0]:
				_arc(kit, s * 0.09, 0.09, 0.05, -0.1, 0.01, INK, -s * 0.35)
		&"mouth_smile":
			_arc(kit, 0.0, -0.115, 0.06, -0.8, 0.009, INK, 0.0)
		&"mouth_grin":
			_on_face(kit, 0.0, -0.12, Vector3(0.075, 0.05, 0.012), MOUTH, 0.0)
			_on_face(kit, 0.0, -0.14, Vector3(0.045, 0.024, 0.008), TONGUE, 0.008)
			_on_face(kit, 0.0, -0.093, Vector3(0.06, 0.013, 0.006), EYE_WHITE, 0.01)
		&"mouth_worry":
			_arc(kit, 0.0, -0.13, 0.05, 0.5, 0.009, INK, 0.0)
		&"mouth_o":
			_on_face(kit, 0.0, -0.125, Vector3(0.032, 0.04, 0.01), MOUTH, 0.0)
		&"cheeks":
			for s: float in [-1.0, 1.0]:
				_on_face(kit, s * 0.16, -0.075, Vector3(0.045, 0.026, 0.008), CHEEK, 0.0)
		&"sweat":
			var at: Vector3 = _face_point(0.17, 0.1) + Vector3(0.03, 0.0, -0.02)
			kit.ellipsoid(at, Vector3(0.022, 0.03, 0.02), 4, 7, SWEAT)
			kit.frustum(at + Vector3(0.0, 0.02, 0.0), Vector3.UP, 0.035, 0.019, 0.0, 6, SWEAT)
	return kit.commit()


## A point on the front of the head ball at face offset (x, y) from the head
## center (+y up).
static func _face_point(x: float, y: float) -> Vector3:
	var r: Vector3 = HEAD_RADII
	var k: float = 1.0 - (x / r.x) * (x / r.x) - (y / r.y) * (y / r.y)
	var z: float = -r.z * sqrt(maxf(k, 0.0))
	return HEAD_CENTER + Vector3(x, y, z)


static func _face_normal(x: float, y: float) -> Vector3:
	var p: Vector3 = _face_point(x, y) - HEAD_CENTER
	var r: Vector3 = HEAD_RADII
	return Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()


## A flat oval lying on the face (lifted `lift` off the skin).
static func _on_face(kit: MeshKit, x: float, y: float, radii: Vector3, color: Color, lift: float) -> void:
	var n: Vector3 = _face_normal(x, y)
	var at: Vector3 = _face_point(x, y) + n * (lift + radii.z * 0.35)
	kit.ellipsoid(at, radii, 4, 10, color, Basis.looking_at(-n))


## A drawn curve on the face (eyelid, brow, mouth): `bend` > 0 bulges up,
## < 0 sags down (a smile); `tilt` turns the whole stroke.
static func _arc(kit: MeshKit, x: float, y: float, half_width: float, bend: float, thickness: float,
		color: Color, tilt: float) -> void:
	var steps: int = 6
	var prev := Vector3.ZERO
	for i: int in steps + 1:
		var u: float = float(i) / float(steps) * 2.0 - 1.0
		var px: float = u * half_width
		var py: float = (1.0 - u * u) * bend * half_width * 0.6
		var rx: float = px * cos(tilt) - py * sin(tilt)
		var ry: float = px * sin(tilt) + py * cos(tilt)
		var n: Vector3 = _face_normal(x + rx, y + ry)
		var p: Vector3 = _face_point(x + rx, y + ry) + n * 0.006
		if i > 0:
			kit.bar(prev, p, thickness, color)
		prev = p
