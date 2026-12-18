class_name TrashModels
extends RefCounted
## Original, procedurally built low-poly models for every trash type.
##
## Conventions (same as the boats): +Y is up, y = 0 is the calm water line,
## the model's origin is where it pivots when waves tilt it. Parts below the
## water line are hidden by the (opaque) sea, so they're kept to a minimum.
##
## Areas painted with MeshKit.primary() / MeshKit.secondary() get the piece's
## paint job (TrashType.paint_primary / paint_secondary), so one mesh makes
## many different-looking bottles, cans, crates...
##
## Triangle budgets matter here: up to 100,000 pieces can be on screen, so the
## common types (bottles, cans, bags) stay under ~180 triangles.

# Fixed (non-paint) colors. Art constants, not gameplay tuning.
const SILVER := Color("c9d3dc")
const SILVER_DARK := Color("8d99a6")
const WOOD_SHADOW := Color("4a2c18")
const RUBBER_DARK := Color("2a2a33")
const CART_METAL := Color("c3ccd6")
const GRILLE := Color("5d5a66")
const MAGNET_RED := Color("ef476f")
const DUCK_GOLD := Color("ffc93c")
const DUCK_GOLD_DEEP := Color("f0a91e")
const DUCK_BEAK := Color("ff8a2b")
const DUCK_EYE := Color("1d1a2e")
const WHITE := Color("ffffff")

## Every builder by name (TrashType.mesh_builder).
const BUILDERS: Array[StringName] = [
	&"plastic_bottle", &"soda_can", &"plastic_bag", &"takeout_box", &"crate",
	&"oil_barrel", &"tire", &"shopping_cart", &"fridge", &"golden_duck",
]


static func build(builder: StringName) -> ArrayMesh:
	var kit := MeshKit.new()
	match builder:
		&"plastic_bottle":
			_bottle(kit)
		&"soda_can":
			_can(kit)
		&"plastic_bag":
			_bag(kit)
		&"takeout_box":
			_takeout(kit)
		&"crate":
			_crate(kit)
		&"oil_barrel":
			_barrel(kit)
		&"tire":
			_tire(kit)
		&"shopping_cart":
			_cart(kit)
		&"fridge":
			_fridge(kit)
		&"golden_duck":
			_duck(kit)
		_:
			push_warning("TrashModels: unknown builder '%s', using a bottle." % builder)
			_bottle(kit)
	return kit.commit()


## Plastic bottle lying on its side: body, a bold label band and a cap.
static func _bottle(kit: MeshKit) -> void:
	kit.shininess = 0.45
	var p := MeshKit.primary()
	var s := MeshKit.secondary()
	var profile := PackedVector2Array([
		Vector2(0.044, 0.0), Vector2(0.055, 0.022), Vector2(0.055, 0.085),
		Vector2(0.057, 0.165), Vector2(0.055, 0.2), Vector2(0.026, 0.255),
		Vector2(0.03, 0.262), Vector2(0.03, 0.3),
	])
	var colors := PackedColorArray([MeshKit.primary(0.9), p, s, p, p, s, s])
	kit.lathe(Vector3(-0.15, 0.012, 0.0), Vector3.RIGHT, profile, 6, colors)


## Soda can on its side: silver rims, painted body with a contrasting stripe.
static func _can(kit: MeshKit) -> void:
	kit.shininess = 0.9
	var p := MeshKit.primary()
	var profile := PackedVector2Array([
		Vector2(0.046, 0.0), Vector2(0.058, 0.012), Vector2(0.058, 0.07),
		Vector2(0.059, 0.13), Vector2(0.058, 0.188), Vector2(0.046, 0.2),
	])
	var colors := PackedColorArray([SILVER, p, MeshKit.secondary(), p, SILVER])
	kit.lathe(Vector3(-0.1, 0.018, 0.0), Vector3.RIGHT, profile, 8, colors)
	# Pull tab on the top end.
	kit.box(Vector3(0.101, 0.035, 0.0), Vector3(0.006, 0.03, 0.022), SILVER_DARK)


## Crumpled plastic bag: a lumpy pillow with two handle loops.
static func _bag(kit: MeshKit) -> void:
	kit.shininess = 0.15
	kit.ellipsoid(Vector3(0.0, 0.018, 0.0), Vector3(0.17, 0.055, 0.13), 4, 7, MeshKit.primary(),
			Basis(Vector3.UP, 0.4), 0.3, 3)
	var handle := MeshKit.secondary(0.92)
	kit.torus(Vector3(-0.05, 0.06, -0.1), Vector3.RIGHT, 0.045, 0.011, 6, 3, handle)
	kit.torus(Vector3(0.045, 0.055, -0.115), Vector3(1.0, 0.0, 0.25), 0.042, 0.011, 6, 3, handle)


## Foam clamshell takeout box with the lid popped open and noodles escaping.
static func _takeout(kit: MeshKit) -> void:
	kit.shininess = 0.1
	var p := MeshKit.primary()
	_tapered_box(kit, -0.025, Vector2(0.16, 0.12), Vector2(0.2, 0.16), 0.065, p)
	# The lid hinges at the back edge and gapes open.
	var hinge := Vector3(0.0, 0.04, -0.08)
	kit.xform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(24.0)), hinge) * Transform3D(Basis.IDENTITY, -hinge)
	_tapered_box(kit, 0.04, Vector2(0.2, 0.16), Vector2(0.17, 0.13), 0.035, MeshKit.primary(0.95))
	kit.xform = Transform3D.IDENTITY
	var noodle := MeshKit.secondary()
	kit.bar(Vector3(-0.05, 0.05, 0.075), Vector3(-0.06, -0.01, 0.11), 0.013, noodle)
	kit.bar(Vector3(0.0, 0.05, 0.078), Vector3(0.015, 0.0, 0.12), 0.013, noodle)
	kit.bar(Vector3(0.05, 0.05, 0.075), Vector3(0.06, 0.02, 0.1), 0.013, noodle)


## Slatted wooden crate: dark inside, painted slats, corner posts.
static func _crate(kit: MeshKit) -> void:
	kit.xform = Transform3D(Basis(Vector3.FORWARD, deg_to_rad(5.0)), Vector3(0.0, 0.08, 0.0))
	var h: float = 0.19
	kit.box(Vector3.ZERO, Vector3(0.37, 0.37, 0.37), WOOD_SHADOW)
	var post := MeshKit.secondary()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(Vector3(sx * (h - 0.02), 0.0, sz * (h - 0.02)), Vector3(0.05, 0.4, 0.05), post)
	var slat_y: Array[float] = [-0.12, 0.0, 0.12]
	for i: int in slat_y.size():
		var y: float = slat_y[i]
		var col: Color = MeshKit.primary(1.0 if i != 1 else 0.9)
		kit.box(Vector3(0.0, y, h), Vector3(0.34, 0.085, 0.024), col)
		kit.box(Vector3(0.0, y, -h), Vector3(0.34, 0.085, 0.024), col)
		kit.box(Vector3(h, y, 0.0), Vector3(0.024, 0.085, 0.34), col)
		kit.box(Vector3(-h, y, 0.0), Vector3(0.024, 0.085, 0.34), col)
	for x: float in [-0.12, 0.0, 0.12]:
		kit.box(Vector3(x, h, 0.0), Vector3(0.085, 0.024, 0.36), MeshKit.primary(0.95))
	kit.xform = Transform3D.IDENTITY


## Steel drum on its side: rolled ribs, a contrasting band and a bung cap.
static func _barrel(kit: MeshKit) -> void:
	kit.shininess = 0.5
	var p := MeshKit.primary()
	var rim := MeshKit.primary(0.82)
	var profile := PackedVector2Array([
		Vector2(0.18, 0.0), Vector2(0.2, 0.02), Vector2(0.2, 0.135), Vector2(0.215, 0.145),
		Vector2(0.2, 0.155), Vector2(0.2, 0.235), Vector2(0.2, 0.325), Vector2(0.2, 0.405),
		Vector2(0.215, 0.415), Vector2(0.2, 0.425), Vector2(0.2, 0.54), Vector2(0.18, 0.56),
	])
	var colors := PackedColorArray([rim, p, p, p, p, MeshKit.secondary(), p, p, p, p, rim])
	kit.lathe(Vector3(-0.28, 0.04, 0.0), Vector3.RIGHT, profile, 10, colors)
	kit.frustum(Vector3(0.28, 0.12, 0.06), Vector3.RIGHT, 0.014, 0.03, 0.026, 6, GRILLE)


## A tire floating flat: chunky tread blocks and a bright sidewall stripe.
static func _tire(kit: MeshKit) -> void:
	kit.shininess = 0.05
	var paint := func(seg: int, side: int) -> Color:
		if side == 1:
			return MeshKit.secondary()
		if side == 0 or side == 5:
			return MeshKit.primary(0.72 if seg % 2 == 0 else 1.0)
		return MeshKit.primary()
	kit.torus_painted(Vector3(0.0, 0.012, 0.0), Vector3.UP, 0.2, 0.075, 14, 6, paint)


## A shopping cart tipped over on its side, half sunk. Wire basket, handle, wheels.
static func _cart(kit: MeshKit) -> void:
	kit.shininess = 0.6
	kit.xform = Transform3D(Basis(Vector3.BACK, deg_to_rad(-78.0)), Vector3(0.18, -0.06, 0.0))
	var w: float = 0.016
	var m := CART_METAL
	var b0: Array[Vector3] = [Vector3(-0.16, 0.18, -0.24), Vector3(0.16, 0.18, -0.24), Vector3(0.16, 0.18, 0.2), Vector3(-0.16, 0.18, 0.2)]
	var b1: Array[Vector3] = [Vector3(-0.21, 0.5, -0.31), Vector3(0.21, 0.5, -0.31), Vector3(0.21, 0.5, 0.29), Vector3(-0.21, 0.5, 0.29)]
	for i: int in 4:
		var j: int = (i + 1) % 4
		kit.bar(b0[i], b0[j], w, m)
		kit.bar(b1[i], b1[j], w, m)
		kit.bar(b0[i], b1[i], w, m)
		kit.bar(b0[i].lerp(b1[i], 0.5), b0[j].lerp(b1[j], 0.5), w * 0.8, m)
	# Upright wires along the long sides and the ends.
	for k: int in 4:
		var t: float = float(k + 1) / 5.0
		kit.bar(b0[0].lerp(b0[3], t), b1[0].lerp(b1[3], t), w * 0.8, m)
		kit.bar(b0[1].lerp(b0[2], t), b1[1].lerp(b1[2], t), w * 0.8, m)
	for k: int in 2:
		var t: float = float(k + 1) / 3.0
		kit.bar(b0[0].lerp(b0[1], t), b1[0].lerp(b1[1], t), w * 0.8, m)
		kit.bar(b0[3].lerp(b0[2], t), b1[3].lerp(b1[2], t), w * 0.8, m)
	# Handle (painted plastic grip) behind the basket.
	var hl := Vector3(-0.2, 0.58, 0.38)
	var hr := Vector3(0.2, 0.58, 0.38)
	kit.bar(b1[3], hl, w, m)
	kit.bar(b1[2], hr, w, m)
	kit.bar(hl, hr, 0.04, MeshKit.primary())
	# Chassis, legs and wheels.
	for sx: float in [-0.14, 0.14]:
		kit.bar(Vector3(sx, 0.05, -0.26), Vector3(sx, 0.05, 0.24), w * 1.3, m)
		kit.bar(Vector3(sx, 0.05, -0.22), Vector3(sx, 0.18, -0.22), w, m)
		kit.bar(Vector3(sx, 0.05, 0.19), Vector3(sx, 0.18, 0.19), w, m)
		for wz: float in [-0.25, 0.23]:
			kit.frustum(Vector3(sx - 0.012, 0.035, wz), Vector3.RIGHT, 0.024, 0.034, 0.034, 6, RUBBER_DARK)
	kit.xform = Transform3D.IDENTITY


## A retro fridge floating on its back, doors up, with chrome handles.
static func _fridge(kit: MeshKit) -> void:
	kit.shininess = 0.55
	# Built standing up (doors facing +Z), then laid on its back and tilted.
	var lay := Basis(Vector3.FORWARD, deg_to_rad(10.0)) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))
	kit.xform = Transform3D(lay, Vector3(0.0, 0.02, 0.0))
	var p := MeshKit.primary()
	kit.box(Vector3.ZERO, Vector3(0.4, 0.72, 0.34), MeshKit.primary(0.9))
	# Rounded top: a fat half-cylinder along the top edge.
	kit.frustum(Vector3(-0.2, 0.34, 0.0), Vector3.RIGHT, 0.4, 0.17, 0.17, 8, MeshKit.primary(0.9))
	# Doors (freezer on top), a dark seam and handles.
	kit.box(Vector3(0.0, -0.11, 0.18), Vector3(0.37, 0.46, 0.03), p)
	kit.box(Vector3(0.0, 0.25, 0.18), Vector3(0.37, 0.2, 0.03), p)
	kit.box(Vector3(0.0, 0.135, 0.182), Vector3(0.38, 0.018, 0.026), GRILLE)
	var chrome := MeshKit.secondary()
	kit.box(Vector3(0.15, -0.02, 0.21), Vector3(0.03, 0.16, 0.03), chrome)
	kit.box(Vector3(0.15, 0.22, 0.21), Vector3(0.03, 0.08, 0.03), chrome)
	# Kick-plate grille and a fridge magnet.
	kit.box(Vector3(0.0, -0.33, 0.172), Vector3(0.34, 0.05, 0.02), GRILLE)
	kit.box(Vector3(-0.1, 0.27, 0.198), Vector3(0.05, 0.05, 0.012), MAGNET_RED)
	kit.xform = Transform3D.IDENTITY


## The legendary Golden Rubber Duck. Shiny, smug, worth a fortune.
static func _duck(kit: MeshKit) -> void:
	kit.shininess = 1.0
	kit.ellipsoid(Vector3(0.0, 0.06, 0.02), Vector3(0.11, 0.085, 0.14), 5, 8, DUCK_GOLD)
	# Little wings and a perky tail.
	kit.ellipsoid(Vector3(0.1, 0.08, 0.04), Vector3(0.025, 0.05, 0.08), 3, 6, DUCK_GOLD_DEEP)
	kit.ellipsoid(Vector3(-0.1, 0.08, 0.04), Vector3(0.025, 0.05, 0.08), 3, 6, DUCK_GOLD_DEEP)
	kit.frustum(Vector3(0.0, 0.08, 0.13), Vector3(0.0, 0.7, 0.7), 0.08, 0.045, 0.0, 6, DUCK_GOLD)
	# Head, beak and eyes.
	kit.ellipsoid(Vector3(0.0, 0.18, -0.07), Vector3(0.075, 0.072, 0.075), 5, 8, DUCK_GOLD)
	kit.shininess = 0.6
	kit.ellipsoid(Vector3(0.0, 0.165, -0.15), Vector3(0.042, 0.017, 0.042), 3, 6, DUCK_BEAK)
	kit.shininess = 1.0
	for sx: float in [-1.0, 1.0]:
		kit.ellipsoid(Vector3(sx * 0.04, 0.2, -0.125), Vector3(0.016, 0.02, 0.012), 3, 5, DUCK_EYE)
		kit.box(Vector3(sx * 0.044, 0.207, -0.136), Vector3(0.007, 0.007, 0.004), WHITE)


## A box that is wider (or narrower) at the top than at the bottom.
static func _tapered_box(kit: MeshKit, y0: float, bottom: Vector2, top: Vector2, height: float, color: Color) -> void:
	var y1: float = y0 + height
	var b: Array[Vector3] = [Vector3(-bottom.x, y0, -bottom.y), Vector3(bottom.x, y0, -bottom.y),
			Vector3(bottom.x, y0, bottom.y), Vector3(-bottom.x, y0, bottom.y)]
	var t: Array[Vector3] = [Vector3(-top.x, y1, -top.y), Vector3(top.x, y1, -top.y),
			Vector3(top.x, y1, top.y), Vector3(-top.x, y1, top.y)]
	for i: int in 4:
		b[i] = b[i] * Vector3(0.5, 1.0, 0.5)
		t[i] = t[i] * Vector3(0.5, 1.0, 0.5)
	for i: int in 4:
		var j: int = (i + 1) % 4
		var mid: Vector3 = (b[i] + b[j] + t[i] + t[j]) * 0.25
		kit.quad(b[i], b[j], t[j], t[i], color, Vector3(mid.x, 0.0, mid.z))
	kit.quad(t[0], t[1], t[2], t[3], color, Vector3.UP)
	kit.quad(b[0], b[1], b[2], b[3], color, Vector3.DOWN)
