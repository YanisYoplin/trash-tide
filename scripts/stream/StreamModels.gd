class_name StreamModels
extends RefCounted
## The chat events' props (Phase 8), all original and built in code with
## MeshKit, in the same chunky cel-shaded style as the boats:
##   eco_bomb       a round green "cleanup bomb" with a leafy fuse
##   seaplane       a little yellow float plane (propeller separate, it spins)
##   banner         the cloth banner the plane tows (the name goes on it)
##   garbage_truck  a boxy truck with a compactor back
##   meteor         a rock-and-junk clump (the fire is toon smoke)
##   cargo_ship     a long container ship with a bridge at the back
##   container      one shipping container (they topple off the ship)
##   cleanup_boat   a small sailing boat with a scoop net out front
##   tornado        a twisted funnel (tornado.gdshader spins its stripes)
##   wave           a curling wave, unit size (x across, y up, z forward)
##   shield         a bubble (chat_shield.gdshader)
##   star_balloon   a gold star balloon carrying a sack (a new follower)
##   heart_balloon  a pink heart balloon carrying a sack (stream likes)
## Every model's front is -Z and it sits on y = 0 (the waterline) unless
## its doc says otherwise. Pure: no nodes, no autoloads.

const GREEN := Color("4bbf5a")
const GREEN_DARK := Color("2e7d3a")
const LEAF := Color("8ee05a")
const CREAM := Color("fff1cf")
const YELLOW := Color("ffc93c")
const RED := Color("e8453c")
const RED_DARK := Color("a8292a")
const BLUE := Color("3d7ee0")
const NAVY := Color("23395b")
const GLASS := Color("9fd8ff")
const STEEL := Color("8a96a3")
const DARK := Color("2f3640")
const ROCK := Color("6b5a4e")
const ROCK_DARK := Color("4a3d35")
const WHITE := Color("f5f7fa")
const RUST := Color("b0582a")
const PINK := Color("ff5c93")
const TRUCK_GREEN := Color("5aa860")
const CONTAINER_COLORS: Array[Color] = [Color("e8453c"), Color("3d7ee0"), Color("ffc93c"), Color("4bbf5a"),
		Color("f08a24"), Color("8e5bd6"), Color("1fb5a8")]


## About 1.6 m tall, centred on its middle (it falls and tumbles).
static func eco_bomb() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.45
	kit.ellipsoid(Vector3.ZERO, Vector3(0.75, 0.75, 0.75), 8, 14, GREEN)
	kit.shininess = 0.1
	# A white band with a darker rim round its middle.
	kit.torus(Vector3.ZERO, Vector3.UP, 0.75, 0.07, 16, 4, CREAM)
	# Tail fins (it falls fins up).
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0
		var d := Vector3(cos(a), 0.0, sin(a))
		kit.tri(Vector3(0.0, 0.45, 0.0) + d * 0.35, Vector3(0.0, 1.05, 0.0) + d * 0.55,
				Vector3(0.0, 1.05, 0.0) + d * 0.12, GREEN_DARK, d.cross(Vector3.UP))
	kit.frustum(Vector3(0.0, 0.6, 0.0), Vector3.UP, 0.42, 0.22, 0.15, 10, GREEN_DARK)
	# The leafy fuse at the bottom (the end that hits the water).
	kit.bar(Vector3(0.0, -0.7, 0.0), Vector3(0.05, -0.95, 0.0), 0.06, ROCK_DARK)
	kit.tri(Vector3(0.05, -0.92, 0.0), Vector3(0.35, -1.05, 0.12), Vector3(0.2, -0.85, -0.05), LEAF, Vector3.BACK)
	kit.tri(Vector3(0.05, -0.92, 0.0), Vector3(-0.25, -1.08, -0.1), Vector3(-0.1, -0.86, 0.08), LEAF, Vector3.FORWARD)
	return kit.commit()


## A float plane about 7 m long, 9 m wingspan. Front = -Z. Its nose (where the
## propeller goes) is at z = -3.4, y = 2.6.
static func seaplane() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.35
	# Fuselage: a turned body along -Z.
	var prof := PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.55, 0.6), Vector2(0.68, 1.6),
			Vector2(0.62, 3.0), Vector2(0.4, 4.6), Vector2(0.18, 6.2)])
	var cols := PackedColorArray([RED, YELLOW, YELLOW, YELLOW, RED])
	kit.lathe(Vector3(0.0, 2.6, -3.4), Vector3.BACK, prof, 12, cols)
	# Cockpit bubble.
	kit.ellipsoid(Vector3(0.0, 3.15, -1.9), Vector3(0.45, 0.4, 0.8), 6, 10, GLASS)
	# Wings (high wing), with red tips.
	kit.box(Vector3(0.0, 3.35, -1.6), Vector3(8.0, 0.16, 1.4), YELLOW)
	kit.box(Vector3(4.3, 3.35, -1.6), Vector3(0.6, 0.18, 1.4), RED)
	kit.box(Vector3(-4.3, 3.35, -1.6), Vector3(0.6, 0.18, 1.4), RED)
	# Tail: fin and stabilizers.
	kit.tri(Vector3(0.0, 2.8, 2.0), Vector3(0.0, 4.2, 2.8), Vector3(0.0, 2.8, 2.9), RED, Vector3.RIGHT)
	kit.box(Vector3(0.0, 2.75, 2.5), Vector3(2.6, 0.1, 0.7), YELLOW)
	kit.shininess = 0.15
	# Two floats under the plane, on struts.
	for side: float in [-1.0, 1.0]:
		var fx: float = 1.3 * side
		var fprof := PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.32, 0.5), Vector2(0.34, 2.4),
				Vector2(0.24, 3.6), Vector2(0.05, 4.0)])
		kit.lathe(Vector3(fx, 0.35, -2.4), Vector3.BACK, fprof, 8,
				PackedColorArray([WHITE, WHITE, RED, WHITE]))
		kit.bar(Vector3(fx, 0.55, -1.6), Vector3(fx * 0.4, 2.2, -1.6), 0.08, DARK)
		kit.bar(Vector3(fx, 0.55, -0.3), Vector3(fx * 0.4, 2.2, -0.3), 0.08, DARK)
		kit.bar(Vector3(fx, 0.55, -1.0), Vector3(fx * 2.4, 3.3, -1.4), 0.06, DARK)
	# Propeller hub.
	kit.frustum(Vector3(0.0, 2.6, -3.4), Vector3.FORWARD, 0.4, 0.2, 0.02, 8, RED_DARK)
	return kit.commit()


## The two-blade propeller (spins round -Z), centred on its hub.
static func propeller() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.0, 0.0), Vector3(2.2, 0.18, 0.05), DARK)
	kit.box(Vector3(1.05, 0.0, 0.0), Vector3(0.12, 0.2, 0.06), WHITE)
	kit.box(Vector3(-1.05, 0.0, 0.0), Vector3(0.12, 0.2, 0.06), WHITE)
	return kit.commit()


## A towed banner 9 m long, 1.8 m tall, its front edge at z = 0 (it trails
## behind along +Z). Cream cloth with a red border; the name is a Label3D.
## Where the banner's tow rope ends, from the banner pole's middle (m, model
## units): ActLitterbug puts this point on the plane's tail.
const BANNER_TOW := Vector3(0.0, 0.9, -3.4)


static func banner() -> ArrayMesh:
	var kit := MeshKit.new()
	var w: float = 9.0
	var h: float = 1.8
	# A baked ripple that grows toward the free end, like cloth in the wind.
	var point := func(s: float, t: float) -> Vector3: return Vector3(sin(s * 4.0) * 0.22 * s, (t - 0.5) * h, s * w)
	var paint := func(s: float, t: float) -> Color:
		return RED if t < 0.13 or t > 0.87 or s > 0.95 else CREAM
	var flex := func(s: float, _t: float) -> Vector2: return Vector2(0.0, s)
	kit.cloth(point, paint, flex, 24, 8, Vector3.RIGHT)
	kit.bar(Vector3(0.0, -h * 0.5, 0.0), Vector3(0.0, h * 0.5, 0.0), 0.06, DARK)
	# The tow line: a bridle from both ends of the pole, then one rope forward
	# and up to the plane's tail (BANNER_TOW).
	var knot := Vector3(0.0, 0.0, -1.0)
	kit.bar(Vector3(0.0, h * 0.5, 0.0), knot, 0.03, DARK)
	kit.bar(Vector3(0.0, -h * 0.5, 0.0), knot, 0.03, DARK)
	kit.bar(knot, BANNER_TOW, 0.03, DARK)
	return kit.commit()


## A garbage truck 7 m long, about 3.4 m tall, wheels on y = 0. Front = -Z.
static func garbage_truck() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.3
	# Chassis and bumper.
	kit.box(Vector3(0.0, 0.75, 0.0), Vector3(2.3, 0.35, 6.8), DARK)
	kit.box(Vector3(0.0, 0.7, -3.45), Vector3(2.4, 0.3, 0.2), STEEL)
	# Cab.
	kit.box(Vector3(0.0, 1.75, -2.65), Vector3(2.3, 1.9, 1.5), WHITE)
	kit.box(Vector3(0.0, 2.15, -3.41), Vector3(2.0, 0.8, 0.05), GLASS)
	kit.box(Vector3(1.16, 2.15, -2.75), Vector3(0.05, 0.7, 0.9), GLASS)
	kit.box(Vector3(-1.16, 2.15, -2.75), Vector3(0.05, 0.7, 0.9), GLASS)
	kit.box(Vector3(0.0, 2.75, -2.65), Vector3(2.0, 0.12, 0.5), YELLOW)
	# The big box body with a stripe, and the slanted compactor at the back.
	kit.box(Vector3(0.0, 2.0, 0.55), Vector3(2.5, 2.6, 4.6), TRUCK_GREEN)
	kit.box(Vector3(0.0, 1.55, 0.55), Vector3(2.52, 0.3, 4.62), CREAM)
	kit.quad(Vector3(-1.25, 3.3, 2.85), Vector3(1.25, 3.3, 2.85), Vector3(1.25, 0.95, 3.5),
			Vector3(-1.25, 0.95, 3.5), Color("467f4b"), Vector3(0.0, 0.3, 1.0))
	kit.box(Vector3(0.0, 2.1, 3.15), Vector3(2.4, 0.18, 0.6), STEEL, Basis(Vector3.RIGHT, -0.35))
	# Wheels.
	for z: float in [-2.6, 1.0, 2.3]:
		for side: float in [-1.0, 1.0]:
			kit.frustum(Vector3(1.05 * side, 0.55, z), Vector3.RIGHT * side, 0.3, 0.55, 0.55, 10, DARK)
			kit.disc(Vector3(1.05 * side + 0.31 * side, 0.55, z), Vector3.RIGHT * side, 0.25, 8, STEEL)
	# Beacon lights on the cab.
	kit.frustum(Vector3(0.6, 2.7, -2.4), Vector3.UP, 0.18, 0.1, 0.08, 6, Color("ff9a1f"))
	kit.frustum(Vector3(-0.6, 2.7, -2.4), Vector3.UP, 0.18, 0.1, 0.08, 6, Color("ff9a1f"))
	return kit.commit()


## A flaming junk clump about 2.4 m across, centred on its middle.
static func meteor() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3(1.0, 0.9, 1.1), 6, 9, ROCK, Basis.IDENTITY, 0.18, 7)
	kit.ellipsoid(Vector3(0.5, 0.3, -0.2), Vector3(0.5, 0.45, 0.55), 4, 7, ROCK_DARK, Basis.IDENTITY, 0.2, 3)
	# Junk stuck in it: a crate, a can, a tire.
	kit.box(Vector3(-0.6, 0.6, 0.3), Vector3(0.7, 0.6, 0.6), Color("b07a43"), Basis(Vector3(1, 1, 0).normalized(), 0.5))
	kit.frustum(Vector3(0.3, 0.75, 0.6), Vector3(0.3, 1.0, 0.2).normalized(), 0.5, 0.18, 0.18, 8, RED)
	kit.torus(Vector3(-0.2, -0.75, -0.5), Vector3(0.2, 1.0, 0.4).normalized(), 0.35, 0.13, 10, 4, DARK)
	kit.box(Vector3(0.7, -0.3, 0.6), Vector3(0.5, 0.15, 0.4), BLUE, Basis(Vector3.FORWARD, 0.7))
	return kit.commit()


## A container ship 46 m long, 9 m wide. Front = -Z, waterline y = 0. The
## container rows on deck are part of it; container() is a loose one.
static func cargo_ship() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.15
	var half_w: float = 4.5
	var bow: float = -23.0
	# Hull: a long box with a pointed bow and a red bottom band.
	kit.box(Vector3(0.0, 1.6, 2.0), Vector3(half_w * 2.0, 3.2, 42.0), NAVY)
	kit.box(Vector3(0.0, -0.3, 2.0), Vector3(half_w * 2.0 - 0.2, 0.8, 41.6), RED_DARK)
	var tip := Vector3(0.0, 3.2, bow)
	var low_tip := Vector3(0.0, -0.6, bow + 2.5)
	kit.quad(Vector3(half_w, 3.2, -19.0), tip, low_tip, Vector3(half_w, -0.6, -19.0), NAVY, Vector3(1.0, 0.0, -1.0))
	kit.quad(Vector3(-half_w, 3.2, -19.0), tip, low_tip, Vector3(-half_w, -0.6, -19.0), NAVY, Vector3(-1.0, 0.0, -1.0))
	kit.tri(Vector3(half_w, 3.2, -19.0), tip, Vector3(-half_w, 3.2, -19.0), STEEL, Vector3.UP)
	kit.box(Vector3(0.0, 3.25, 2.0), Vector3(half_w * 2.0 - 0.4, 0.1, 41.0), STEEL)
	kit.box(Vector3(0.0, 2.6, 0.0), Vector3(half_w * 2.0 + 0.05, 0.25, 44.0), WHITE)
	# The bridge at the back: a white tower with windows and a funnel.
	kit.box(Vector3(0.0, 6.6, 17.5), Vector3(8.4, 6.6, 5.0), WHITE)
	kit.box(Vector3(0.0, 9.0, 15.0), Vector3(8.6, 1.0, 0.08), GLASS)
	kit.box(Vector3(0.0, 7.4, 15.0), Vector3(7.0, 0.6, 0.08), GLASS)
	kit.box(Vector3(0.0, 10.15, 17.5), Vector3(10.0, 0.3, 4.4), WHITE)
	kit.frustum(Vector3(0.0, 9.9, 19.8), Vector3.UP, 3.0, 1.1, 0.95, 10, RED)
	kit.torus(Vector3(0.0, 12.6, 19.8), Vector3.UP, 0.95, 0.12, 10, 3, DARK)
	# Stacks of containers: 6 rows, 3 across, 2 or 3 high.
	for row: int in 6:
		var z: float = -14.0 + float(row) * 4.9
		for col: int in 3:
			var high: int = 2 + int((row + col) % 3 == 0)
			for lvl: int in high:
				var c: Color = CONTAINER_COLORS[(row * 3 + col * 5 + lvl * 2) % CONTAINER_COLORS.size()]
				kit.box(Vector3(-2.7 + 2.7 * float(col), 4.6 + 2.6 * float(lvl), z),
						Vector3(2.5, 2.5, 4.6), c)
	# Hull number stripe and a little mast up front.
	kit.box(Vector3(half_w + 0.03, 2.2, -14.0), Vector3(0.05, 0.6, 3.0), WHITE)
	kit.bar(Vector3(0.0, 3.2, -17.0), Vector3(0.0, 9.5, -17.0), 0.25, STEEL)
	return kit.commit()


## One 6 m container, centred on its middle.
static func container(color_index: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var c: Color = CONTAINER_COLORS[posmod(color_index, CONTAINER_COLORS.size())]
	kit.box(Vector3.ZERO, Vector3(2.5, 2.5, 5.8), c)
	for k: int in 7:
		var z: float = -2.4 + 0.8 * float(k)
		kit.box(Vector3(1.27, 0.0, z), Vector3(0.04, 2.3, 0.18), c.darkened(0.25))
		kit.box(Vector3(-1.27, 0.0, z), Vector3(0.04, 2.3, 0.18), c.darkened(0.25))
	kit.box(Vector3(0.0, 0.0, 2.92), Vector3(2.2, 2.2, 0.05), c.darkened(0.15))
	return kit.commit()


## A cleanup sailboat 5 m long with a scoop net out front. Front = -Z.
## `color` paints the hull and the sail stripe.
static func cleanup_boat(color: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.25
	# Hull: two slanted sides, a flat deck, a pointy bow.
	var pts: Array[Vector3] = [Vector3(0.0, 0.7, -2.6), Vector3(0.95, 0.75, -1.0), Vector3(1.0, 0.75, 1.6),
			Vector3(0.7, 0.75, 2.3), Vector3(-0.7, 0.75, 2.3), Vector3(-1.0, 0.75, 1.6), Vector3(-0.95, 0.75, -1.0)]
	var keel: Array[Vector3] = [Vector3(0.0, -0.35, -2.2), Vector3(0.6, -0.2, -0.8), Vector3(0.65, -0.2, 1.5),
			Vector3(0.45, -0.1, 2.2), Vector3(-0.45, -0.1, 2.2), Vector3(-0.65, -0.2, 1.5), Vector3(-0.6, -0.2, -0.8)]
	for k: int in pts.size():
		var n: int = (k + 1) % pts.size()
		var mid: Vector3 = (pts[k] + pts[n]) * 0.5
		kit.quad(pts[k], pts[n], keel[n], keel[k], color, Vector3(mid.x, -0.2, mid.z))
	for k: int in range(1, pts.size() - 1):
		kit.tri(pts[0], pts[k], pts[k + 1], Color("c99a63"), Vector3.UP)
	kit.box(Vector3(0.0, 0.78, 0.0), Vector3(2.0, 0.06, 4.6), WHITE)
	# Mast, boom and a triangle sail with a stripe.
	kit.bar(Vector3(0.0, 0.75, -0.4), Vector3(0.0, 5.2, -0.4), 0.12, Color("8a5a34"))
	kit.bar(Vector3(0.0, 1.5, -0.4), Vector3(0.0, 1.5, 2.0), 0.08, Color("8a5a34"))
	kit.flex = Vector2(0.6, 0.2)
	var sail_pt := func(s: float, t: float) -> Vector3:
		return Vector3(0.0, 1.6 + 3.5 * t, -0.35 + 2.3 * s * (1.0 - t))
	var sail_col := func(_s: float, t: float) -> Color: return color if t > 0.42 and t < 0.56 else CREAM
	var sail_flex := func(s: float, t: float) -> Vector2: return Vector2(s * (1.0 - t) * 4.0, s * 0.5)
	kit.cloth(sail_pt, sail_col, sail_flex, 4, 6, Vector3.RIGHT)
	kit.flex = Vector2.ZERO
	# The scoop net out front on two arms.
	kit.bar(Vector3(0.6, 0.8, -1.4), Vector3(1.3, 0.25, -3.2), 0.07, STEEL)
	kit.bar(Vector3(-0.6, 0.8, -1.4), Vector3(-1.3, 0.25, -3.2), 0.07, STEEL)
	kit.torus(Vector3(0.0, 0.25, -3.2), Vector3.FORWARD, 1.3, 0.06, 14, 3, YELLOW)
	kit.ellipsoid(Vector3(0.0, 0.25, -2.7), Vector3(1.15, 0.55, 0.6), 4, 10, Color("d8e6ea"))
	# A pennant at the top.
	kit.tri(Vector3(0.0, 5.2, -0.4), Vector3(0.0, 4.85, -0.4), Vector3(0.0, 5.05, 0.5), color, Vector3.RIGHT)
	return kit.commit()


## A twisting funnel, 1 unit tall (y 0..1), radius 0.12 at the bottom and
## 0.5 at the top; uv.x = around, uv.y = up (tornado.gdshader paints it).
static func tornado() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 22
	var sides: int = 20
	for r: int in rings:
		for s: int in sides:
			var quad: Array[Vector2i] = [Vector2i(s, r), Vector2i(s + 1, r), Vector2i(s + 1, r + 1),
					Vector2i(s, r), Vector2i(s + 1, r + 1), Vector2i(s, r + 1)]
			for q: Vector2i in quad:
				var v: float = float(q.y) / float(rings)
				var u: float = float(q.x) / float(sides)
				var radius: float = tornado_radius(v)
				var a: float = u * TAU
				var p := Vector3(cos(a) * radius, v, sin(a) * radius)
				st.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized())
				st.set_uv(Vector2(u, v))
				st.add_vertex(p)
	return st.commit()


## The funnel's radius at height v (0 = water, 1 = top), in units of its
## width: the same shape tornado() builds.
static func tornado_radius(v: float) -> float:
	return 0.12 + 0.38 * pow(v, 1.6) + 0.03 * sin(v * 9.0)


## Junk whirling round the TRASHNADO: crates, bottles, cans and tyres on a
## spiral just outside a funnel TORNADO_DEBRIS_SIZE.x wide and .y tall (m).
## ActTrashnado spins it and scales it to the real funnel.
const TORNADO_DEBRIS_SIZE := Vector2(18.0, 34.0)


static func tornado_debris() -> ArrayMesh:
	var kit := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var colors: Array[Color] = [RED, BLUE, YELLOW, GREEN, CREAM, RUST, GLASS, Color("c46be0")]
	var n: int = 46
	for k: int in n:
		var v: float = lerpf(0.08, 0.97, float(k) / float(n - 1))
		var a: float = float(k) * 2.4 + rng.randf_range(-0.3, 0.3)
		var radius: float = tornado_radius(v) * TORNADO_DEBRIS_SIZE.x + rng.randf_range(0.8, 2.6)
		var at := Vector3(cos(a) * radius, v * TORNADO_DEBRIS_SIZE.y, sin(a) * radius)
		var size: float = rng.randf_range(0.55, 1.25)
		var col: Color = colors[rng.randi() % colors.size()]
		var tilt := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		match k % 4:
			0:
				kit.box(at, Vector3(size, size * 0.8, size), RUST if col == GLASS else col)
			1:
				kit.bar(at - tilt * size * 0.6, at + tilt * size * 0.6, size * 0.22, col)
			2:
				kit.bar(at - tilt * size * 0.3, at + tilt * size * 0.3, size * 0.3, STEEL)
			_:
				kit.bar(at - tilt * size * 0.12, at + tilt * size * 0.12, size * 0.5, DARK)
	return kit.commit()


## A curling wave, 1 unit across (x -0.5..0.5), about 1 unit tall, rolling
## toward -Z. Deep blue at the back, teal face, a white foam lip.
static func wave() -> ArrayMesh:
	var kit := MeshKit.new()
	# The cross-section (z, y), from the back slope over the crest to the lip.
	var prof: Array[Vector2] = [Vector2(1.4, 0.0), Vector2(0.9, 0.35), Vector2(0.45, 0.72), Vector2(0.1, 0.95),
			Vector2(-0.25, 1.0), Vector2(-0.5, 0.88), Vector2(-0.62, 0.66), Vector2(-0.55, 0.48),
			Vector2(-0.38, 0.42), Vector2(-0.3, 0.25), Vector2(-0.35, 0.0)]
	var colors: Array[Color] = [Color("1d4fa3"), Color("2463c4"), Color("2f7fd8"), Color("dff6ff"),
			Color("ffffff"), Color("ffffff"), Color("e6fbff"), Color("4ac6d8"), Color("36a8cf"), Color("2a8ccc")]
	var segs: int = 40
	for k: int in segs:
		var x0: float = -0.5 + float(k) / float(segs)
		var x1: float = -0.5 + float(k + 1) / float(segs)
		# Each slice wobbles forward a little so the front isn't a ruler line.
		var w0: float = 0.12 * sin(x0 * 19.0) + 0.06 * sin(x0 * 41.0)
		var w1: float = 0.12 * sin(x1 * 19.0) + 0.06 * sin(x1 * 41.0)
		for p: int in prof.size() - 1:
			var a := Vector3(x0, prof[p].y, prof[p].x + w0 * prof[p].y)
			var b := Vector3(x1, prof[p].y, prof[p].x + w1 * prof[p].y)
			var c := Vector3(x1, prof[p + 1].y, prof[p + 1].x + w1 * prof[p + 1].y)
			var d := Vector3(x0, prof[p + 1].y, prof[p + 1].x + w0 * prof[p + 1].y)
			# Outward = the air side: the profile runs back-to-front over the
			# crest, so the air is on its left.
			var dz: float = prof[p + 1].x - prof[p].x
			var dy: float = prof[p + 1].y - prof[p].y
			kit.quad(a, b, c, d, colors[p], Vector3(0.0, -dz, dy))
	return kit.commit()


## A five-pointed star balloon about 2 m across with a sack of trash on a
## string. Centred on the balloon; it faces -Z (and looks the same from behind).
static func star_balloon() -> ArrayMesh:
	var edge := PackedVector2Array()
	for k: int in 10:
		var a: float = PI * 0.5 + TAU * float(k) / 10.0
		edge.append(Vector2(cos(a), sin(a)) * (1.15 if k % 2 == 0 else 0.62))
	return _balloon(edge, YELLOW)


## The same with a heart.
static func heart_balloon() -> ArrayMesh:
	var edge := PackedVector2Array()
	for k: int in 28:
		var a: float = TAU * float(k) / 28.0
		edge.append(Vector2(16.0 * pow(sin(a), 3.0),
				13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a) + 2.0) / 15.0)
	return _balloon(edge, PINK)


## Blows an outline up into a puffy balloon, and hangs a tied sack under it.
static func _balloon(edge: PackedVector2Array, color: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.smooth_shading = true
	kit.shininess = 0.5
	var low: float = 0.0
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0.0, 0.0, side)
		var middle := out * 0.5
		for k: int in edge.size():
			var a: Vector2 = edge[k]
			var b: Vector2 = edge[(k + 1) % edge.size()]
			low = minf(low, a.y)
			var a1 := Vector3(a.x * 0.6, a.y * 0.6, side * 0.4)
			var b1 := Vector3(b.x * 0.6, b.y * 0.6, side * 0.4)
			kit.tri(middle, a1, b1, color, out)
			kit.quad(a1, Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), b1, color, out)
	kit.shininess = 0.0
	kit.frustum(Vector3(0.0, low - 0.14, 0.0), Vector3.UP, 0.18, 0.13, 0.04, 8, color.darkened(0.2))
	kit.bar(Vector3(0.0, low - 0.1, 0.0), Vector3(0.0, low - 0.95, 0.0), 0.05, CREAM)
	kit.frustum(Vector3(0.0, low - 1.15, 0.0), Vector3.UP, 0.25, 0.1, 0.2, 8, DARK)
	kit.ellipsoid(Vector3(0.0, low - 1.5, 0.0), Vector3(0.52, 0.46, 0.52), 6, 10, DARK, Basis.IDENTITY, 0.08, 5)
	return kit.commit()


## A smooth unit sphere for the Chat Shield bubble.
static func shield() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	var arr: Array = sphere.get_mesh_arrays()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
