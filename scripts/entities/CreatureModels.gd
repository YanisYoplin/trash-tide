class_name CreatureModels
extends RefCounted
## The wildlife that comes back to clean water (Phase 4), built from MeshKit
## shapes: original, chunky, toon-colored. Every model faces -Z (forward),
## +Y is up, and its middle sits at the origin (perched gulls stand on it).
##
## Tails point toward +Z and wings/flippers stick out along X, because the
## creature shader moves vertices by where they sit (creature_motion).
## Sizes are in meters; Wildlife scales them.

## Fish are light here: each school's own color is multiplied in (Wildlife).
const FISH_BACK := Color("ffffff")
const FISH_BELLY := Color("fffaf0")
const FISH_FIN := Color("c9c2cf")
const EYE_WHITE := Color("fbfbf6")
const EYE_DARK := Color("1b1726")
const GULL_WHITE := Color("f7f6f2")
const GULL_GREY := Color("a9b4c2")
const GULL_TIP := Color("2b2d38")
const GULL_BEAK := Color("ffc23d")
const GULL_LEGS := Color("f08a3c")
const SHELL := Color("5f8a3a")
const SHELL_DARK := Color("3f6a2a")
const SHELL_RIM := Color("e9d48a")
const TURTLE_SKIN := Color("9cbf5a")
const DOLPHIN := Color("6f93b8")
const DOLPHIN_DARK := Color("4f7398")
const DOLPHIN_BELLY := Color("e6eef5")
const ORCA_BLACK := Color("22242e")
const ORCA_WHITE := Color("f5f6f3")
const ORCA_SADDLE := Color("9aa3b0")
const WHALE := Color("3e5169")
const WHALE_DARK := Color("2e3d52")
const WHALE_BELLY := Color("e3e9ee")
const WHALE_GROOVE := Color("b9c4cf")
## How many rings a lofted body gets from nose to tail (more = rounder, with
## smoother marking edges).
const LOFT_RINGS: int = 52


## A little reef fish, about 34 cm long.
static func fish() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3(0.045, 0.066, 0.15), 6, 10, FISH_BACK)
	kit.ellipsoid(Vector3(0.0, -0.02, -0.01), Vector3(0.039, 0.046, 0.125), 5, 9, FISH_BELLY)
	# Tail (two lobes) and back fin: flat, so both sides get a face.
	_fin(kit, Vector3(0.0, 0.0, 0.12), Vector3(0.0, 0.08, 0.25), Vector3(0.0, 0.005, 0.2), FISH_FIN, Vector3.RIGHT)
	_fin(kit, Vector3(0.0, 0.0, 0.12), Vector3(0.0, -0.005, 0.2), Vector3(0.0, -0.07, 0.24), FISH_FIN, Vector3.RIGHT)
	_fin(kit, Vector3(0.0, 0.055, -0.05), Vector3(0.0, 0.12, 0.03), Vector3(0.0, 0.05, 0.08), FISH_FIN, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		var side := Vector3(s, 0.0, -0.35).normalized()
		kit.disc(Vector3(s * 0.041, 0.016, -0.095), side, 0.019, 8, EYE_WHITE)
		kit.disc(Vector3(s * 0.0435, 0.016, -0.1), side, 0.011, 8, EYE_DARK)
	return kit.commit()


## A seagull in flight: wings out along X (about 1 m tip to tip).
static func gull_flying() -> ArrayMesh:
	var kit := MeshKit.new()
	_gull_body(kit, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# Long swept wings: wide at the shoulder, bent at the wrist, black tips.
		# Each strip: how far out, where its front and back edges are.
		_wing_strip(kit, s, Vector3(0.03, -0.1, 0.1), Vector3(0.24, -0.15, 0.06), GULL_GREY)
		_wing_strip(kit, s, Vector3(0.24, -0.15, 0.06), Vector3(0.44, -0.07, 0.07), GULL_GREY)
		_wing_strip(kit, s, Vector3(0.44, -0.07, 0.07), Vector3(0.58, 0.05, 0.1), GULL_TIP)
	return kit.commit()


## One strip of a wing between two spots (x = how far out, y = front edge,
## z = back edge): grey-backed, white underneath.
static func _wing_strip(kit: MeshKit, s: float, a: Vector3, b: Vector3, top: Color) -> void:
	var under: Color = top if top == GULL_TIP else GULL_WHITE
	var a0 := Vector3(s * a.x, 0.035, a.y)
	var a1 := Vector3(s * a.x, 0.03, a.z)
	var b0 := Vector3(s * b.x, 0.035, b.y)
	var b1 := Vector3(s * b.x, 0.03, b.z)
	kit.quad(a0, b0, b1, a1, top, Vector3.UP)
	var drop := Vector3(0.0, -0.016, 0.0)
	kit.quad(a0 + drop, b0 + drop, b1 + drop, a1 + drop, under, Vector3.DOWN)
	kit.quad(a0, b0, b0 + drop, a0 + drop, top, Vector3.FORWARD)
	kit.quad(a1, b1, b1 + drop, a1 + drop, top, Vector3.BACK)


## A seagull standing on the boat, wings folded. Its feet are at the origin.
static func gull_perched() -> ArrayMesh:
	var kit := MeshKit.new()
	var up := Vector3(0.0, 0.15, 0.0)
	_gull_body(kit, up)
	for s: float in [-1.0, 1.0]:
		kit.ellipsoid(up + Vector3(s * 0.058, 0.025, 0.04), Vector3(0.028, 0.05, 0.17), 4, 8, GULL_GREY)
		kit.ellipsoid(up + Vector3(s * 0.045, 0.03, 0.2), Vector3(0.022, 0.03, 0.07), 3, 6, GULL_TIP)
		kit.bar(Vector3(s * 0.025, 0.1, 0.0), Vector3(s * 0.025, 0.0, 0.0), 0.012, GULL_LEGS)
		kit.box(Vector3(s * 0.025, 0.006, -0.025), Vector3(0.04, 0.012, 0.06), GULL_LEGS)
	return kit.commit()


static func _gull_body(kit: MeshKit, at: Vector3) -> void:
	kit.ellipsoid(at, Vector3(0.068, 0.066, 0.2), 6, 10, GULL_WHITE)
	kit.ellipsoid(at + Vector3(0.0, 0.05, -0.18), Vector3(0.055, 0.055, 0.062), 5, 9, GULL_WHITE)
	kit.frustum(at + Vector3(0.0, 0.04, -0.23), Vector3(0.0, -0.08, -1.0), 0.075, 0.019, 0.004, 6, GULL_BEAK)
	_fin(kit, at + Vector3(-0.05, 0.01, 0.15), at + Vector3(0.0, 0.012, 0.31), at + Vector3(0.05, 0.01, 0.15),
			GULL_GREY, Vector3.UP)
	for s: float in [-1.0, 1.0]:
		kit.disc(at + Vector3(s * 0.05, 0.068, -0.205), Vector3(s, 0.1, -0.4).normalized(), 0.011, 6, EYE_DARK)


## A sea turtle, shell about 80 cm long. The front flippers are the paddles.
static func turtle() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3(0.0, -0.03, 0.0), Vector3(0.34, 0.05, 0.42), 4, 12, SHELL_RIM)
	kit.ellipsoid(Vector3(0.0, 0.02, 0.0), Vector3(0.31, 0.12, 0.4), 6, 12, SHELL, Basis.IDENTITY, 0.025, 7)
	for p: Vector3 in [Vector3(0.0, 0.125, 0.0), Vector3(-0.14, 0.095, -0.15), Vector3(0.14, 0.095, -0.15),
			Vector3(-0.14, 0.095, 0.15), Vector3(0.14, 0.095, 0.15)]:
		kit.ellipsoid(p, Vector3(0.085, 0.03, 0.095), 3, 7, SHELL_DARK)
	kit.ellipsoid(Vector3(0.0, 0.01, -0.5), Vector3(0.085, 0.075, 0.12), 5, 9, TURTLE_SKIN)
	for s: float in [-1.0, 1.0]:
		kit.disc(Vector3(s * 0.07, 0.04, -0.56), Vector3(s, 0.2, -0.5).normalized(), 0.016, 6, EYE_DARK)
		kit.ellipsoid(Vector3(s * 0.42, -0.02, -0.2), Vector3(0.22, 0.025, 0.075), 3, 8, TURTLE_SKIN,
				Basis(Vector3.UP, -s * 0.35))
		kit.ellipsoid(Vector3(s * 0.25, -0.03, 0.34), Vector3(0.09, 0.02, 0.06), 3, 6, TURTLE_SKIN,
				Basis(Vector3.UP, s * 0.5))
	kit.frustum(Vector3(0.0, -0.02, 0.4), Vector3(0.0, 0.0, 1.0), 0.12, 0.035, 0.005, 5, TURTLE_SKIN)
	return kit.commit()


# -----------------------------------------------------------------------------
# The big swimmers (remodelled after Phase 6): dolphins, orcas and the
# humpback. Each body is ONE smooth skin "lofted" through oval rings from nose
# to tail, and its markings are painted onto that skin by where each face sits
# (no stuck-on patches that poke out or flicker). Fins and flukes are thick
# blades with a lens-shaped cross-section, so they show from every side and
# get an ink outline instead of vanishing edge-on.
# -----------------------------------------------------------------------------

## A bottlenose-style dolphin, about 2.6 m long (original design).
static func dolphin() -> ArrayMesh:
	# Rings from beak to tail: Vector4(z, half width, half height, center height).
	var body: Array[Vector4] = [
		Vector4(-1.2, 0.0, 0.0, -0.07), Vector4(-1.17, 0.035, 0.03, -0.07),
		Vector4(-1.08, 0.055, 0.05, -0.07), Vector4(-0.98, 0.075, 0.07, -0.065),
		Vector4(-0.93, 0.11, 0.115, -0.04), Vector4(-0.86, 0.16, 0.18, -0.005),
		Vector4(-0.74, 0.2, 0.235, 0.015), Vector4(-0.58, 0.23, 0.27, 0.02),
		Vector4(-0.38, 0.255, 0.295, 0.015), Vector4(-0.12, 0.265, 0.305, 0.01),
		Vector4(0.15, 0.255, 0.29, 0.005), Vector4(0.4, 0.22, 0.255, 0.0),
		Vector4(0.62, 0.17, 0.205, 0.0), Vector4(0.82, 0.115, 0.15, 0.0),
		Vector4(0.98, 0.075, 0.11, 0.0), Vector4(1.1, 0.05, 0.075, 0.0),
		Vector4(1.2, 0.035, 0.045, 0.0), Vector4(1.28, 0.0, 0.0, 0.0),
	]
	var paint := func(z: float, a: float) -> Color:
		var up: float = sin(a)
		# White belly and lower jaw; the line drops away toward the tail.
		var belly: float = -0.15 - 0.55 * clampf((z - 0.45) / 0.7, 0.0, 1.0) + 0.2 * clampf((-0.9 - z) / 0.15, 0.0, 1.0)
		if up < belly:
			return DOLPHIN_BELLY
		# Darker cape along the back, narrowing toward the tail.
		if z > -0.88 and z < 0.75 and up > lerpf(0.5, 0.97, clampf((z + 0.2) / 0.95, 0.0, 1.0)):
			return DOLPHIN_DARK
		return DOLPHIN
	var kit := MeshKit.new()
	kit.smooth_shading = true
	kit.shininess = 0.25
	_loft(kit, body, 24, paint)
	kit.shininess = 0.0
	_back_fin(kit, Vector3(0.0, 0.22, -0.12), Vector3(0.0, 0.22, 0.34), Vector3(0.0, 0.6, 0.36),
			0.05, 0.07, 0.03, DOLPHIN_DARK)
	_flukes(kit, Vector3(0.0, 0.0, 1.1), 0.42, 0.24, 0.3, 0.05, 0.03, DOLPHIN_DARK, DOLPHIN)
	for s: float in [-1.0, 1.0]:
		_paddle(kit, Vector3(s * 0.19, -0.13, -0.48), Vector3(s * 0.19, -0.13, -0.3),
				Vector3(s * 0.47, -0.27, -0.17), 0.035, -0.01, 0.022, DOLPHIN_DARK, DOLPHIN)
	kit.smooth_shading = false
	_eyes(kit, body, -0.7, 0.12, 0.032)
	return kit.commit()


## An orca, about 5.5 m long: black and white, tall back fin.
static func orca() -> ArrayMesh:
	var body: Array[Vector4] = [
		Vector4(-2.32, 0.0, 0.0, -0.04), Vector4(-2.29, 0.16, 0.14, -0.04),
		Vector4(-2.2, 0.3, 0.27, -0.03), Vector4(-2.04, 0.41, 0.39, -0.02),
		Vector4(-1.8, 0.5, 0.5, -0.01), Vector4(-1.45, 0.57, 0.59, 0.0),
		Vector4(-1.0, 0.615, 0.65, 0.02), Vector4(-0.5, 0.635, 0.68, 0.03),
		Vector4(0.0, 0.625, 0.68, 0.03), Vector4(0.5, 0.58, 0.64, 0.03),
		Vector4(1.0, 0.5, 0.57, 0.04), Vector4(1.5, 0.39, 0.47, 0.04),
		Vector4(1.95, 0.28, 0.37, 0.04), Vector4(2.35, 0.18, 0.27, 0.04),
		Vector4(2.65, 0.11, 0.19, 0.03), Vector4(2.85, 0.07, 0.12, 0.03),
		Vector4(2.98, 0.04, 0.06, 0.03), Vector4(3.04, 0.0, 0.0, 0.03),
	]
	var paint := func(z: float, a: float) -> Color:
		var up: float = sin(a)
		# The white oval patch above and behind the eye.
		var ez: float = (z + 1.42) / 0.4
		var eu: float = (up - 0.3) / 0.2
		if ez * ez + eu * eu < 1.0:
			return ORCA_WHITE
		# White chin and belly, sweeping up the flank behind the back fin.
		var sweep: float = smoothstep(0.35, 1.0, z) * (1.0 - smoothstep(1.55, 2.1, z))
		var line: float = -0.6 + 0.68 * sweep
		if z < -1.65:
			line = -0.3
		if up < line and z > -2.26 and z < 2.1:
			return ORCA_WHITE
		# The grey "saddle" just behind the back fin.
		var sz: float = (z - 0.85) / 0.42
		var su: float = (up - 1.0) / 0.28
		if sz * sz + su * su < 1.0:
			return ORCA_SADDLE
		return ORCA_BLACK
	var kit := MeshKit.new()
	kit.smooth_shading = true
	kit.shininess = 0.15
	_loft(kit, body, 28, paint)
	kit.shininess = 0.0
	_back_fin(kit, Vector3(0.0, 0.55, -0.4), Vector3(0.0, 0.55, 0.55), Vector3(0.0, 1.8, 0.15),
			0.05, 0.1, 0.07, ORCA_BLACK)
	_flukes(kit, Vector3(0.0, 0.03, 2.55), 0.95, 0.5, 0.62, 0.1, 0.07, ORCA_BLACK, ORCA_WHITE)
	for s: float in [-1.0, 1.0]:
		_paddle(kit, Vector3(s * 0.42, -0.38, -1.15), Vector3(s * 0.42, -0.38, -0.7),
				Vector3(s * 1.15, -0.72, -0.55), 0.12, 0.15, 0.055, ORCA_BLACK, ORCA_BLACK)
	kit.smooth_shading = false
	_eyes(kit, body, -1.82, 0.06, 0.05)
	return kit.commit()


## A humpback whale, about 13 m long with its flukes, with its huge flippers.
static func whale() -> ArrayMesh:
	var body: Array[Vector4] = [
		Vector4(-5.7, 0.0, 0.0, -0.25), Vector4(-5.62, 0.4, 0.22, -0.25),
		Vector4(-5.4, 0.75, 0.45, -0.22), Vector4(-5.0, 1.0, 0.65, -0.18),
		Vector4(-4.4, 1.2, 0.86, -0.13), Vector4(-3.6, 1.35, 1.06, -0.08),
		Vector4(-2.7, 1.43, 1.22, -0.05), Vector4(-1.7, 1.46, 1.33, -0.02),
		Vector4(-0.6, 1.42, 1.38, 0.0), Vector4(0.5, 1.32, 1.36, 0.03),
		Vector4(1.6, 1.13, 1.28, 0.07), Vector4(2.6, 0.9, 1.12, 0.1),
		Vector4(3.5, 0.66, 0.88, 0.12), Vector4(4.3, 0.45, 0.66, 0.12),
		Vector4(5.0, 0.3, 0.47, 0.11), Vector4(5.6, 0.2, 0.32, 0.1),
		Vector4(6.05, 0.11, 0.17, 0.1), Vector4(6.3, 0.0, 0.0, 0.1),
	]
	var segments: int = 30
	const GROOVES: float = 22.0 # stripe pairs around the whole body
	var paint := func(z: float, a: float) -> Color:
		var up: float = sin(a)
		# Throat grooves: pale stripes running from the chin to the belly.
		if up < -0.5 and z > -5.45 and z < 0.7:
			# (their own spacing, wider than a skin patch, so the clean-edge cut sees them)
			return WHALE_GROOVE if posmod(floori(a / TAU * GROOVES), 2) == 0 else WHALE_BELLY
		if up < -0.62 and z < 2.0:
			return WHALE_BELLY
		return WHALE
	var kit := MeshKit.new()
	kit.smooth_shading = true
	kit.shininess = 0.1
	_loft(kit, body, segments, paint)
	kit.shininess = 0.0
	_back_fin(kit, Vector3(0.0, 1.0, 1.4), Vector3(0.0, 1.0, 2.6), Vector3(0.0, 1.62, 2.35),
			0.15, 0.12, 0.12, WHALE_DARK)
	_flukes(kit, Vector3(0.0, 0.1, 5.5), 2.3, 0.95, 1.5, 0.18, 0.14, WHALE_DARK, WHALE_BELLY)
	for s: float in [-1.0, 1.0]:
		_paddle(kit, Vector3(s * 1.15, -0.65, -2.0), Vector3(s * 1.15, -0.65, -1.2),
				Vector3(s * 4.2, -1.45, -0.2), 0.25, 0.18, 0.14, WHALE_DARK, WHALE_BELLY, 0.07)
	# Knobbly bumps scattered over the top of the head and the jaw (sunk
	# partway into the skin). Spots: x = z along the body, y = angle.
	for spot: Vector2 in [Vector2(-5.3, 1.57), Vector2(-5.0, 1.32), Vector2(-4.9, 1.85), Vector2(-4.6, 1.5),
			Vector2(-4.4, 1.2), Vector2(-4.3, 1.95), Vector2(-4.0, 1.62), Vector2(-3.8, 1.3),
			Vector2(-5.2, -0.05), Vector2(-4.7, -0.15), Vector2(-5.2, PI + 0.05), Vector2(-4.7, PI + 0.15)]:
		kit.ellipsoid(_surface(body, spot.x, spot.y, -0.03), Vector3(0.1, 0.07, 0.1), 3, 6, WHALE_DARK)
	kit.smooth_shading = false
	_eyes(kit, body, -3.4, -0.12, 0.12)
	return kit.commit()


## One smooth body through oval rings along Z, nose first. Each ring is
## Vector4(z, half width, half height, center height); a zero-size ring closes
## the end in a point. paint.call(z, angle) -> Color picks each face's color
## from where it sits: z along the body, angle around it (0 = right flank,
## PI/2 = back, -PI/2 = belly; sin(angle) runs -1 belly .. 1 back).
static func _loft(kit: MeshKit, key_rings: Array[Vector4], segments: int, paint: Callable) -> void:
	var rings: Array[Vector4] = _smooth_rings(key_rings, LOFT_RINGS)
	for i: int in rings.size() - 1:
		for j: int in segments:
			_paint_quad(kit, rings[i], rings[i + 1], TAU * float(j) / float(segments),
					TAU * float(j + 1) / float(segments), paint)


## One patch of skin between two rings and two angles. If a marking's edge
## crosses it, the patch is cut along that edge (found by asking `paint`), so
## markings get smooth, straight-cut borders instead of stair steps.
## Corners go around: (ring 0, a0), (ring 0, a1), (ring 1, a1), (ring 1, a0);
## in `at`, x = 0..1 from ring 0 to ring 1 and y = the angle.
static func _paint_quad(kit: MeshKit, r0: Vector4, r1: Vector4, a0: float, a1: float, paint: Callable) -> void:
	var a_mid: float = (a0 + a1) * 0.5
	var facing := Vector3(cos(a_mid), sin(a_mid), 0.0)
	var at: Array[Vector2] = [Vector2(0.0, a0), Vector2(0.0, a1), Vector2(1.0, a1), Vector2(1.0, a0)]
	var pos: Array[Vector3] = []
	var cols: Array[Color] = []
	var changes: int = 0
	for c: Vector2 in at:
		pos.append(_ring_point(r0.lerp(r1, c.x), c.y))
		var col: Color = paint.call(lerpf(r0.x, r1.x, c.x), c.y)
		cols.append(col)
	for k: int in 4:
		if cols[k] != cols[(k + 1) % 4]:
			changes += 1
	if changes == 0:
		kit.quad(pos[0], pos[1], pos[2], pos[3], cols[0], facing)
		return
	if changes > 3:
		# A checkerboard corner (rare): one color from the middle.
		var middle: Color = paint.call(lerpf(r0.x, r1.x, 0.5), a_mid)
		kit.quad(pos[0], pos[1], pos[2], pos[3], middle, facing)
		return
	# Walk around the corners; every color change adds the crossing point to
	# both sides. Each color then owns one convex piece of the patch.
	var pieces: Dictionary[Color, PackedVector3Array] = {}
	for k: int in 4:
		var n: int = (k + 1) % 4
		_piece(pieces, cols[k]).append(pos[k])
		if cols[k] != cols[n]:
			var x: Vector3 = _crossing(r0, r1, at[k], at[n], pos[k], pos[n], paint)
			_piece(pieces, cols[k]).append(x)
			_piece(pieces, cols[n]).append(x)
	for col: Color in pieces:
		var poly: PackedVector3Array = pieces[col]
		for t: int in range(1, poly.size() - 1):
			kit.tri(poly[0], poly[t], poly[t + 1], col, facing)


static func _piece(pieces: Dictionary[Color, PackedVector3Array], col: Color) -> PackedVector3Array:
	if not pieces.has(col):
		pieces[col] = PackedVector3Array()
	return pieces[col]


## Where along the straight edge p -> q the paint changes color. Always
## searched from the same end, so the two patches sharing an edge agree
## exactly (no cracks).
static func _crossing(r0: Vector4, r1: Vector4, at_p: Vector2, at_q: Vector2, p: Vector3, q: Vector3,
		paint: Callable) -> Vector3:
	var from_at: Vector2 = at_p
	var to_at: Vector2 = at_q
	var from: Vector3 = p
	var to: Vector3 = q
	if at_q.x < at_p.x or (at_q.x == at_p.x and at_q.y < at_p.y):
		from_at = at_q
		to_at = at_p
		from = q
		to = p
	var start: Color = paint.call(lerpf(r0.x, r1.x, from_at.x), from_at.y)
	var lo: float = 0.0
	var hi: float = 1.0
	for _i: int in 10:
		var mid: float = (lo + hi) * 0.5
		var m: Vector2 = from_at.lerp(to_at, mid)
		var col: Color = paint.call(lerpf(r0.x, r1.x, m.x), m.y)
		if col == start:
			lo = mid
		else:
			hi = mid
	return from.lerp(to, (lo + hi) * 0.5)


## Adds rings between the key rings along a smooth curve (Catmull-Rom), about
## `count` in all, so the outline is round and painted markings have smooth edges.
static func _smooth_rings(keys: Array[Vector4], count: int) -> Array[Vector4]:
	var out: Array[Vector4] = []
	var last: int = keys.size() - 1
	var step: float = (keys[last].x - keys[0].x) / float(count)
	for i: int in last:
		var p0: Vector4 = keys[maxi(i - 1, 0)]
		var p1: Vector4 = keys[i]
		var p2: Vector4 = keys[i + 1]
		var p3: Vector4 = keys[mini(i + 2, last)]
		var sub: int = maxi(1, ceili((p2.x - p1.x) / step))
		for k: int in sub:
			var r: Vector4 = p1.cubic_interpolate(p2, p0, p3, float(k) / float(sub))
			out.append(Vector4(r.x, maxf(r.y, 0.0), maxf(r.z, 0.0), r.w))
	out.append(keys[last])
	return out


static func _ring_point(r: Vector4, a: float) -> Vector3:
	return Vector3(r.y * cos(a), r.w + r.z * sin(a), r.x)


## A spot on a lofted body at `z` and `angle`, `lift` meters out from (or,
## negative, into) the skin.
static func _surface(rings: Array[Vector4], z: float, a: float, lift: float = 0.0) -> Vector3:
	var r: Vector4 = rings[0]
	for i: int in rings.size() - 1:
		var r0: Vector4 = rings[i]
		var r1: Vector4 = rings[i + 1]
		if z >= r0.x and z <= r1.x:
			r = r0.lerp(r1, (z - r0.x) / maxf(r1.x - r0.x, 1e-5))
			break
	return Vector3((r.y + lift) * cos(a), r.w + (r.z + lift) * sin(a), z)


## Two eyes (dark disc with a white glint) on a lofted body at `z`, `a`
## radians above the flank line.
static func _eyes(kit: MeshKit, rings: Array[Vector4], z: float, a: float, radius: float) -> void:
	for angle: float in [a, PI - a]:
		var on: Vector3 = _surface(rings, z, angle, radius * 0.25)
		var n: Vector3 = (_surface(rings, z, angle, 1.0) - _surface(rings, z, angle, 0.0)).normalized()
		n = (n + Vector3(0.0, 0.0, -0.3)).normalized()
		var up: Vector3 = (Vector3.UP - n * n.dot(Vector3.UP)).normalized()
		kit.disc(on, n, radius, 10, EYE_DARK)
		kit.disc(on + n * radius * 0.05 + up * radius * 0.4, n, radius * 0.32, 6, EYE_WHITE)


## A thick blade between a leading edge and a trailing edge (matching point
## lists), with a lens-shaped cross-section `half_thick[i]` thick on each side,
## thickest a third of the way back like a real fin. `side` = which way the
## top face looks. Edges are shared, so with smooth shading they look rounded.
static func _blade(kit: MeshKit, lead: PackedVector3Array, trail: PackedVector3Array,
		half_thick: PackedFloat32Array, side: Vector3, top: Color, bottom: Color) -> void:
	for i: int in lead.size() - 1:
		var m0: Vector3 = lead[i].lerp(trail[i], 0.35)
		var m1: Vector3 = lead[i + 1].lerp(trail[i + 1], 0.35)
		for sgn: float in [1.0, -1.0]:
			var face: Vector3 = side * sgn
			var col: Color = top if sgn > 0.0 else bottom
			var u0: Vector3 = m0 + face * half_thick[i]
			var u1: Vector3 = m1 + face * half_thick[i + 1]
			kit.quad(lead[i], lead[i + 1], u1, u0, col, face)
			kit.quad(u0, u1, trail[i + 1], trail[i], col, face)


## A swept-back fin standing up on the back (in the YZ plane). The leading
## edge bulges forward by `bulge`, the trailing edge curves in by `hook`.
static func _back_fin(kit: MeshKit, base_front: Vector3, base_back: Vector3, tip: Vector3,
		bulge: float, hook: float, thick: float, color: Color) -> void:
	_paddle(kit, base_front, base_back, tip, bulge, -hook, thick, color, color, 0.0, Vector3.RIGHT)


## A flipper (or back fin): a blade from its root (front and back corners,
## buried in the body) out to a rounded tip. lead_bulge / trail_bulge push the
## edges outward (negative = curve in). knobs > 0 gives a bumpy leading edge
## (the humpback's). `side` = which way the top face looks (worked out from
## the shape when left at zero: the side facing up).
static func _paddle(kit: MeshKit, root_front: Vector3, root_back: Vector3, tip: Vector3,
		lead_bulge: float, trail_bulge: float, thick: float, top: Color, bottom: Color,
		knobs: float = 0.0, side: Vector3 = Vector3.ZERO) -> void:
	var n: Vector3 = side
	if n == Vector3.ZERO:
		n = (tip - root_front).cross(root_back - root_front).normalized()
		if n.y < 0.0:
			n = -n
	var center: Vector3 = (root_front + root_back + tip) / 3.0
	var steps: int = 10
	var lead := PackedVector3Array()
	var trail := PackedVector3Array()
	var th := PackedFloat32Array()
	for i: int in steps + 1:
		var t: float = float(i) / float(steps)
		var arc: float = sin(PI * t)
		var bump: float = knobs * absf(sin(t * PI * 7.0)) * (1.0 - t)
		lead.append(_bowed(root_front, tip, t, center, n, lead_bulge * arc + bump))
		trail.append(_bowed(root_back, tip, t, center, n, trail_bulge * arc))
		th.append(thick * (1.0 - t * t * t))
	_blade(kit, lead, trail, th, n, top, bottom)


## A point t of the way from a to b, pushed `amount` away from `center`
## (sideways within the blade's plane).
static func _bowed(a: Vector3, b: Vector3, t: float, center: Vector3, n: Vector3, amount: float) -> Vector3:
	var p: Vector3 = a.lerp(b, t)
	var out: Vector3 = (b - a).cross(n).normalized()
	if out.dot(p - center) < 0.0:
		out = -out
	return p + out * amount


## Tail flukes: one crescent blade across the tail, tip to tip. root = middle
## of the leading edge; span = half the width; chord = front-to-back depth in
## the middle; sweep = how far back the tips sit; notch = the dip in the middle
## of the trailing edge; thick = half thickness in the middle.
static func _flukes(kit: MeshKit, root: Vector3, span: float, chord: float, sweep: float,
		notch: float, thick: float, top: Color, bottom: Color) -> void:
	var steps: int = 14
	var lead := PackedVector3Array()
	var trail := PackedVector3Array()
	var th := PackedFloat32Array()
	for i: int in steps + 1:
		var t: float = lerpf(-1.0, 1.0, float(i) / float(steps))
		var a: float = absf(t)
		var lead_z: float = root.z + sweep * pow(a, 1.4)
		var trail_z: float = root.z + chord + (sweep - chord) * a * a - notch * pow(1.0 - a, 6.0)
		lead.append(Vector3(t * span, root.y, lead_z))
		trail.append(Vector3(t * span, root.y, maxf(trail_z, lead_z)))
		th.append(thick * (1.0 - a * a))
	_blade(kit, lead, trail, th, Vector3.UP, top, bottom)


## A flat fin with a face on both sides (`side` = which way one face looks).
static func _fin(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, color: Color, side: Vector3) -> void:
	kit.tri(a, b, c, color, side)
	kit.tri(a, b, c, color, -side)
