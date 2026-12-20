class_name RecyclerModels
extends RefCounted
## Original, procedurally built recycler machines (spec section 8.1):
## Rusty Compactor -> Shredder -> Steam Recycler -> Plasma Recycler -> Black
## Hole Recycler (Phase 5).
##
## Conventions: the machine stands on y = 0, its glowing porthole faces +Z
## (toward the stern, where the camera usually is), the coin chute is on +X.
## Each model has three parts: the toon-shaded body, the glowing core (built
## around its own origin so the core shader can swirl around it) and a part
## that spins while the machine works (rollers, a flywheel, gyro rings).
## layout() says where everything is on each model.


## Where things are on one model (machine space), plus its core colors.
class Layout:
	extends RefCounted
	var hopper_top := Vector3.ZERO
	var chute_mouth := Vector3.ZERO
	var core_center := Vector3.ZERO
	var pick_center := Vector3.ZERO
	var pick_radius: float = 0.36
	## The spinning part: where its middle is and which way its axle points.
	var spinner_center := Vector3.ZERO
	var spinner_axis := Vector3.RIGHT
	## Turns per second while idle / while crunching.
	var spin_idle: float = 0.0
	var spin_busy: float = 0.0
	## The glow (sRGB): its main color and its hot bands.
	var core_color := Color("59ffb8")
	var core_hot := Color("ebffcc")
	## True for the Black Hole: pieces get stretched like spaghetti on the way in.
	var spaghetti: bool = false
	## Puffs of steam out of a stack while working (Steam Recycler), at this spot.
	var puff_from := Vector3.ZERO
	var puffs: bool = false

# Paint (sRGB). Art constants, not gameplay tuning.
const RUST := Color("c8643b")
const RUST_DARK := Color("9a4a2a")
const RUST_LID := Color("8f4a2b")
const IRON := Color("5d5a66")
const STEEL := Color("8f9aa6")
const HOLE := Color("2b2a33")
const BRASS := Color("e9b44c")
const KNOB_RED := Color("e84a3c")
const BOLT := Color("d8d2c4")

## Local positions (machine space) used by the gameplay code.
const RUSTY_HOPPER_TOP := Vector3(0.0, 0.47, 0.0)
const RUSTY_CHUTE_MOUTH := Vector3(0.33, 0.09, 0.05)
const RUSTY_CORE_CENTER := Vector3(-0.06, 0.2, 0.172)
## Rough size for mouse picking: a sphere around the machine.
const RUSTY_PICK_CENTER := Vector3(0.0, 0.26, 0.0)
const RUSTY_PICK_RADIUS: float = 0.36


static func build_body(model_id: StringName) -> ArrayMesh:
	match model_id:
		&"rusty_compactor":
			return _rusty_body()
		&"shredder":
			return _shredder_body()
		&"steam_recycler":
			return _steam_body()
		&"plasma_recycler":
			return _plasma_body()
		&"black_hole_recycler":
			return _black_hole_body()
		_:
			push_warning("RecyclerModels: unknown model '%s', using the Rusty Compactor." % model_id)
			return _rusty_body()


## The glowing part (drawn with the core shader, or the black hole shader).
static func build_core(model_id: StringName) -> ArrayMesh:
	match model_id:
		&"shredder":
			return _porthole_core(0.075)
		&"steam_recycler":
			return _porthole_core(0.085)
		&"plasma_recycler":
			return _plasma_core()
		&"black_hole_recycler":
			return _black_hole_core()
	return _rusty_core()


## The part that spins while the machine works (null for none).
static func build_spinner(model_id: StringName) -> ArrayMesh:
	match model_id:
		&"shredder":
			return _shredder_rollers()
		&"steam_recycler":
			return _steam_flywheel()
		&"plasma_recycler":
			return _plasma_rings()
		&"black_hole_recycler":
			return _black_hole_rings()
	return null


## Where everything is on a model.
static func layout(model_id: StringName) -> Layout:
	var l := Layout.new()
	match model_id:
		&"shredder":
			l.hopper_top = Vector3(0.0, 0.6, 0.0)
			l.chute_mouth = Vector3(0.4, 0.1, 0.06)
			l.core_center = Vector3(-0.12, 0.21, 0.206)
			l.pick_center = Vector3(0.0, 0.3, 0.0)
			l.pick_radius = 0.42
			l.spinner_center = Vector3(0.0, 0.45, 0.0)
			l.spinner_axis = Vector3.RIGHT
			l.spin_idle = 0.3
			l.spin_busy = 2.6
			l.core_color = Color("ffd23f")
			l.core_hot = Color("fff6c8")
		&"steam_recycler":
			l.hopper_top = Vector3(-0.16, 0.86, 0.0)
			l.chute_mouth = Vector3(0.48, 0.12, 0.08)
			l.core_center = Vector3(0.06, 0.36, 0.25)
			l.pick_center = Vector3(0.0, 0.45, 0.0)
			l.pick_radius = 0.55
			l.spinner_center = Vector3(-0.42, 0.3, 0.0)
			l.spinner_axis = Vector3.RIGHT
			l.spin_idle = 0.2
			l.spin_busy = 1.8
			l.core_color = Color("ff8a2b")
			l.core_hot = Color("ffe9a8")
			l.puffs = true
			l.puff_from = Vector3(0.24, 1.12, -0.12)
		&"plasma_recycler":
			l.hopper_top = Vector3(0.0, 1.06, 0.0)
			l.chute_mouth = Vector3(0.52, 0.14, 0.08)
			l.core_center = Vector3(0.0, 0.5, 0.0)
			l.pick_center = Vector3(0.0, 0.55, 0.0)
			l.pick_radius = 0.62
			l.spinner_center = Vector3(0.0, 0.9, 0.0)
			l.spinner_axis = Vector3.UP
			l.spin_idle = 0.25
			l.spin_busy = 2.2
			l.core_color = Color("c45cff")
			l.core_hot = Color("ffd1ff")
		&"black_hole_recycler":
			l.hopper_top = Vector3(0.0, 0.86, 0.0)
			l.chute_mouth = Vector3(0.56, 0.16, 0.1)
			l.core_center = Vector3(0.0, 0.86, 0.0)
			l.pick_center = Vector3(0.0, 0.7, 0.0)
			l.pick_radius = 0.7
			l.spinner_center = Vector3(0.0, 0.86, 0.0)
			l.spinner_axis = Vector3(0.25, 1.0, 0.1).normalized()
			l.spin_idle = 0.15
			l.spin_busy = 0.7
			l.core_color = Color("8a4dff")
			l.core_hot = Color("ffb35c")
			l.spaghetti = true
		_:
			l.hopper_top = RUSTY_HOPPER_TOP
			l.chute_mouth = RUSTY_CHUTE_MOUTH
			l.core_center = RUSTY_CORE_CENTER
			l.pick_center = RUSTY_PICK_CENTER
			l.pick_radius = RUSTY_PICK_RADIUS
	return l


## The Rusty Compactor: a chunky, patched-up crusher with a funnel on top,
## a glowing porthole, a brass coin chute and a hand crank.
static func _rusty_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.2
	# Stubby feet.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(Vector3(sx * 0.17, 0.02, sz * 0.12), Vector3(0.07, 0.04, 0.07), IRON)
	# Body, a riveted iron belt, rust patches and the lid plate.
	kit.box(Vector3(0.0, 0.18, 0.0), Vector3(0.44, 0.28, 0.32), RUST)
	kit.box(Vector3(0.0, 0.11, 0.0), Vector3(0.452, 0.05, 0.332), IRON)
	for i: int in 5:
		var x: float = -0.18 + float(i) * 0.09
		kit.box(Vector3(x, 0.11, 0.168), Vector3(0.018, 0.018, 0.01), BOLT)
	kit.box(Vector3(0.222, 0.24, -0.06), Vector3(0.006, 0.08, 0.12), RUST_DARK)
	kit.box(Vector3(-0.222, 0.2, 0.07), Vector3(0.006, 0.1, 0.08), RUST_DARK)
	kit.box(Vector3(0.12, 0.27, 0.161), Vector3(0.1, 0.05, 0.004), RUST_DARK)
	kit.box(Vector3(0.0, 0.335, 0.0), Vector3(0.46, 0.03, 0.34), RUST_LID)
	# Hopper funnel (square, turned 45 degrees) with a dark mouth.
	kit.frustum(Vector3(0.0, 0.35, 0.0), Vector3.UP, 0.12, 0.11, 0.2, 4, STEEL, false, false)
	kit.disc(Vector3(0.0, 0.44, 0.0), Vector3.UP, 0.17, 4, HOLE)
	kit.torus(Vector3(0.0, 0.47, 0.0), Vector3.UP, 0.2, 0.014, 4, 3, IRON)
	# Brass porthole rim around the glowing core.
	kit.torus(RUSTY_CORE_CENTER, Vector3.BACK, 0.074, 0.02, 10, 4, BRASS)
	# Pressure gauge.
	kit.frustum(Vector3(0.1, 0.205, 0.16), Vector3.BACK, 0.02, 0.035, 0.035, 8, BRASS)
	kit.disc(Vector3(0.1, 0.205, 0.181), Vector3.BACK, 0.028, 8, Color("fff6e0"))
	kit.box(Vector3(0.108, 0.212, 0.184), Vector3(0.004, 0.022, 0.003), KNOB_RED, Basis(Vector3.BACK, -0.7))
	# Coin chute sticking out of the right side.
	kit.shininess = 0.7
	var chute := Basis(Vector3.BACK, deg_to_rad(-22.0))
	kit.box(Vector3(0.27, 0.12, 0.05), Vector3(0.13, 0.03, 0.12), BRASS, chute)
	kit.box(Vector3(0.27, 0.145, 0.105), Vector3(0.13, 0.04, 0.012), BRASS, chute)
	kit.box(Vector3(0.27, 0.145, -0.005), Vector3(0.13, 0.04, 0.012), BRASS, chute)
	kit.shininess = 0.2
	# Hand crank on the left side.
	kit.frustum(Vector3(-0.22, 0.2, 0.0), Vector3.LEFT, 0.05, 0.025, 0.025, 6, IRON)
	kit.box(Vector3(-0.275, 0.16, 0.0), Vector3(0.02, 0.1, 0.03), IRON)
	kit.frustum(Vector3(-0.275, 0.11, 0.0), Vector3.LEFT, 0.06, 0.018, 0.022, 6, KNOB_RED)
	# A stubby smokestack at the back.
	kit.frustum(Vector3(0.14, 0.33, -0.1), Vector3.UP, 0.15, 0.03, 0.035, 8, IRON)
	kit.torus(Vector3(0.14, 0.48, -0.1), Vector3.UP, 0.04, 0.012, 8, 3, IRON)
	return kit.commit()


## The glowing porthole glass plus a little status lamp (drawn with the core shader).
static func _rusty_core() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.disc(Vector3(0.0, 0.0, 0.0), Vector3.BACK, 0.062, 12, Color.WHITE)
	kit.ellipsoid(Vector3(0.0, 0.16, -0.1), Vector3(0.022, 0.022, 0.022), 3, 6, Color.WHITE)
	return kit.commit()


# =============================================================================
# Phase 5: the bigger machines
# =============================================================================

const SHRED_GREEN := Color("3f9e5a")
const SHRED_DARK := Color("2c6e40")
const HAZARD_YELLOW := Color("ffcf3f")
const HAZARD_BLACK := Color("2b2a33")
const BOILER_RED := Color("c8432f")
const BOILER_DARK := Color("8f2e22")
const COPPER := Color("d98a4a")
const PLASMA_WHITE := Color("f2f6f8")
const PLASMA_TEAL := Color("2fb5a8")
const PLASMA_DARK := Color("33405a")
const VOID_PURPLE := Color("3a2d4f")
const LAMP_GREEN := Color("7dff6a")


## A glowing round window for the core shader (centered on the core's origin).
static func _porthole_core(radius: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.disc(Vector3.ZERO, Vector3.BACK, radius, 12, Color.WHITE)
	return kit.commit()


## A brass coin chute sticking out of the +X side, its mouth at `mouth`.
static func _chute(kit: MeshKit, mouth: Vector3, length: float, width: float) -> void:
	kit.shininess = 0.7
	var chute := Basis(Vector3.BACK, deg_to_rad(-22.0))
	var c: Vector3 = mouth + Vector3(-length * 0.45, 0.03, -0.0)
	kit.box(c, Vector3(length, 0.03, width), BRASS, chute)
	kit.box(c + Vector3(0.0, 0.025, width * 0.46), Vector3(length, 0.04, 0.012), BRASS, chute)
	kit.box(c + Vector3(0.0, 0.025, -width * 0.46), Vector3(length, 0.04, 0.012), BRASS, chute)
	kit.shininess = 0.2


# --- Tier 2: the Shredder ---------------------------------------------------------
## A green crusher with a hazard-striped belly and a spiky roller that chews
## the trash in its open mouth.

static func _shredder_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.25
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(Vector3(sx * 0.21, 0.025, sz * 0.15), Vector3(0.08, 0.05, 0.08), IRON)
	kit.box(Vector3(0.0, 0.21, 0.0), Vector3(0.52, 0.32, 0.4), SHRED_GREEN)
	# Hazard stripes round the belly.
	kit.box(Vector3(0.0, 0.08, 0.0), Vector3(0.53, 0.06, 0.41), HAZARD_YELLOW)
	for i: int in 6:
		kit.box(Vector3(-0.21 + float(i) * 0.084, 0.08, 0.206), Vector3(0.028, 0.075, 0.004), HAZARD_BLACK,
				Basis(Vector3.BACK, 0.6))
	# Lid rim and a flared steel mouth around the roller.
	kit.box(Vector3(0.0, 0.375, 0.0), Vector3(0.55, 0.035, 0.43), SHRED_DARK)
	kit.box(Vector3(0.0, 0.48, 0.18), Vector3(0.5, 0.22, 0.02), STEEL, Basis(Vector3.RIGHT, 0.35))
	kit.box(Vector3(0.0, 0.48, -0.18), Vector3(0.5, 0.22, 0.02), STEEL, Basis(Vector3.RIGHT, -0.35))
	kit.box(Vector3(0.25, 0.48, 0.0), Vector3(0.02, 0.22, 0.38), STEEL, Basis(Vector3.BACK, -0.3))
	kit.box(Vector3(-0.25, 0.48, 0.0), Vector3(0.02, 0.22, 0.38), STEEL, Basis(Vector3.BACK, 0.3))
	kit.box(Vector3(0.0, 0.39, 0.0), Vector3(0.44, 0.01, 0.32), HOLE)
	# Porthole rim, a warning lamp and a big red stop button.
	kit.torus(Vector3(-0.12, 0.21, 0.206), Vector3.BACK, 0.085, 0.02, 10, 4, BRASS)
	kit.shininess = 0.6
	kit.frustum(Vector3(0.12, 0.2, 0.2), Vector3.BACK, 0.03, 0.04, 0.035, 10, KNOB_RED)
	kit.box(Vector3(0.12, 0.2, 0.202), Vector3(0.1, 0.1, 0.006), HAZARD_YELLOW)
	kit.frustum(Vector3(0.22, 0.395, -0.17), Vector3.UP, 0.04, 0.03, 0.03, 8, IRON)
	kit.ellipsoid(Vector3(0.22, 0.45, -0.17), Vector3(0.035, 0.035, 0.035), 3, 8, HAZARD_YELLOW)
	kit.shininess = 0.25
	# Exhaust pipe out the back, the chute on the right.
	kit.frustum(Vector3(-0.16, 0.2, -0.2), Vector3.BACK, 0.06, 0.04, 0.04, 8, IRON)
	kit.frustum(Vector3(-0.16, 0.2, -0.26), Vector3.UP, 0.32, 0.035, 0.035, 8, IRON)
	kit.torus(Vector3(-0.16, 0.52, -0.26), Vector3.UP, 0.04, 0.012, 8, 3, HAZARD_BLACK)
	_chute(kit, Vector3(0.4, 0.1, 0.06), 0.16, 0.13)
	return kit.commit()


## The chewing roller: a steel drum with rows of teeth, around its own axle (X).
static func _shredder_rollers() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.5
	kit.frustum(Vector3(-0.21, 0.0, 0.0), Vector3.RIGHT, 0.42, 0.075, 0.075, 10, STEEL)
	kit.shininess = 0.2
	for ring: int in 6:
		var x: float = -0.18 + float(ring) * 0.072
		for k: int in 6:
			var a: float = TAU * float(k) / 6.0 + float(ring) * 0.5
			var d := Vector3(0.0, cos(a), sin(a))
			kit.box(Vector3(x, 0.0, 0.0) + d * 0.09, Vector3(0.03, 0.045, 0.03), IRON, Basis(Vector3.RIGHT, -a))
	return kit.commit()


# --- Tier 3: the Steam Recycler ------------------------------------------------------
## A red-and-brass boiler on an iron plinth: a funnel on top, a tall black
## stack that puffs steam, gauges, a copper pipe and a flywheel at the end.

static func _steam_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.3
	kit.box(Vector3(0.0, 0.04, 0.0), Vector3(0.8, 0.08, 0.52), IRON)
	for sx: float in [-1.0, 1.0]:
		kit.box(Vector3(sx * 0.2, 0.14, 0.0), Vector3(0.08, 0.14, 0.38), IRON)
	# The boiler: a fat drum lying along X with brass bands and domed ends.
	kit.frustum(Vector3(-0.3, 0.36, 0.0), Vector3.RIGHT, 0.6, 0.23, 0.23, 14, BOILER_RED, false, false)
	for x: float in [-0.22, 0.0, 0.22]:
		kit.torus(Vector3(x, 0.36, 0.0), Vector3.RIGHT, 0.232, 0.014, 14, 3, BRASS)
	for sx: float in [-1.0, 1.0]:
		kit.ellipsoid(Vector3(sx * 0.3, 0.36, 0.0), Vector3(0.07, 0.23, 0.23), 4, 14, BOILER_DARK)
	# The furnace door with the glowing porthole.
	kit.box(Vector3(0.06, 0.36, 0.225), Vector3(0.24, 0.24, 0.02), BOILER_DARK)
	kit.torus(Vector3(0.06, 0.36, 0.25), Vector3.BACK, 0.095, 0.022, 10, 4, BRASS)
	# Brass funnel on top (the hopper) with a dark mouth.
	kit.shininess = 0.7
	kit.frustum(Vector3(-0.16, 0.55, 0.0), Vector3.UP, 0.3, 0.08, 0.17, 10, BRASS, false, false)
	kit.disc(Vector3(-0.16, 0.83, 0.0), Vector3.UP, 0.155, 10, HOLE)
	kit.torus(Vector3(-0.16, 0.86, 0.0), Vector3.UP, 0.17, 0.016, 10, 3, BRASS)
	# The smokestack with a red band and a flared top.
	kit.shininess = 0.25
	kit.frustum(Vector3(0.24, 0.55, -0.12), Vector3.UP, 0.5, 0.055, 0.048, 10, HAZARD_BLACK)
	kit.frustum(Vector3(0.24, 1.04, -0.12), Vector3.UP, 0.08, 0.05, 0.09, 10, HAZARD_BLACK, false, true, HOLE)
	kit.torus(Vector3(0.24, 0.92, -0.12), Vector3.UP, 0.053, 0.016, 10, 3, BOILER_RED)
	# Two pressure gauges and a steam whistle.
	for g: Vector3 in [Vector3(-0.08, 0.57, 0.15), Vector3(0.12, 0.58, 0.14)]:
		kit.frustum(g, Vector3(0.0, 0.6, 1.0), 0.03, 0.045, 0.045, 10, BRASS)
		kit.disc(g + Vector3(0.0, 0.6, 1.0).normalized() * 0.031, Vector3(0.0, 0.6, 1.0), 0.036, 10, Color("fff6e0"))
	kit.shininess = 0.8
	kit.frustum(Vector3(0.08, 0.58, -0.05), Vector3.UP, 0.12, 0.022, 0.016, 8, BRASS)
	kit.frustum(Vector3(0.08, 0.7, -0.05), Vector3.UP, 0.05, 0.03, 0.0, 8, BRASS)
	# A copper pipe from the stack down into the boiler.
	kit.shininess = 0.6
	kit.bar(Vector3(0.24, 0.8, -0.06), Vector3(0.36, 0.8, 0.02), 0.035, COPPER)
	kit.bar(Vector3(0.36, 0.8, 0.02), Vector3(0.36, 0.5, 0.1), 0.035, COPPER)
	kit.shininess = 0.2
	# Crank axle out to the flywheel.
	kit.frustum(Vector3(-0.36, 0.3, 0.0), Vector3.LEFT, 0.08, 0.025, 0.025, 8, IRON)
	_chute(kit, Vector3(0.48, 0.12, 0.08), 0.18, 0.14)
	return kit.commit()


## The flywheel: a red rim on brass spokes, around its own axle (X).
static func _steam_flywheel() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.torus(Vector3.ZERO, Vector3.RIGHT, 0.16, 0.025, 16, 4, BOILER_RED)
	kit.shininess = 0.7
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		kit.bar(Vector3.ZERO, Vector3(0.0, cos(a), sin(a)) * 0.15, 0.022, BRASS)
	kit.frustum(Vector3(-0.03, 0.0, 0.0), Vector3.RIGHT, 0.06, 0.04, 0.04, 8, BRASS)
	return kit.commit()


# --- Tier 4: the Plasma Recycler -------------------------------------------------------
## A sleek white capsule on three legs, a glass column of swirling purple
## plasma in its heart and two copper tesla rings spinning round the intake.

static func _plasma_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.35
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.5
		var d := Vector3(cos(a), 0.0, sin(a))
		kit.bar(d * 0.34 + Vector3(0.0, 0.02, 0.0), d * 0.2 + Vector3(0.0, 0.24, 0.0), 0.05, PLASMA_DARK)
		kit.disc(d * 0.34 + Vector3(0.0, 0.005, 0.0), Vector3.UP, 0.06, 8, PLASMA_DARK)
	var base := PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.36, 0.06), Vector2(0.38, 0.12),
			Vector2(0.33, 0.18), Vector2(0.2, 0.2)])
	kit.lathe(Vector3(0.0, 0.2, 0.0), Vector3.UP, base, 16,
			PackedColorArray([PLASMA_WHITE, PLASMA_TEAL, PLASMA_WHITE, PLASMA_WHITE]))
	# Four white struts round the glass column, and a domed cap.
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0.0, sin(a)) * 0.17
		kit.bar(d + Vector3(0.0, 0.38, 0.0), d + Vector3(0.0, 0.78, 0.0), 0.045, PLASMA_WHITE)
	var cap := PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.26, 0.05), Vector2(0.2, 0.12), Vector2(0.11, 0.15)])
	kit.lathe(Vector3(0.0, 0.76, 0.0), Vector3.UP, cap, 16,
			PackedColorArray([PLASMA_TEAL, PLASMA_WHITE, PLASMA_WHITE]), true, false)
	# The intake funnel on top, teal, with a dark mouth.
	kit.frustum(Vector3(0.0, 0.88, 0.0), Vector3.UP, 0.18, 0.1, 0.19, 14, PLASMA_TEAL, false, false)
	kit.disc(Vector3(0.0, 1.04, 0.0), Vector3.UP, 0.175, 14, HOLE)
	# A control panel with a screen, and an antenna with a blinking ball.
	kit.box(Vector3(0.0, 0.3, 0.33), Vector3(0.2, 0.1, 0.03), PLASMA_DARK, Basis(Vector3.RIGHT, -0.4))
	kit.box(Vector3(0.0, 0.305, 0.345), Vector3(0.14, 0.06, 0.005), LAMP_GREEN, Basis(Vector3.RIGHT, -0.4))
	kit.bar(Vector3(-0.18, 0.9, -0.12), Vector3(-0.24, 1.2, -0.16), 0.014, PLASMA_DARK)
	kit.shininess = 0.6
	kit.ellipsoid(Vector3(-0.24, 1.22, -0.16), Vector3(0.03, 0.03, 0.03), 3, 8, KNOB_RED)
	kit.shininess = 0.35
	_chute(kit, Vector3(0.52, 0.14, 0.08), 0.22, 0.14)
	kit.box(Vector3(0.3, 0.24, 0.08), Vector3(0.12, 0.1, 0.16), PLASMA_WHITE)
	return kit.commit()


## The glass column (drawn with the core shader), around the core's origin.
static func _plasma_core() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, -0.2, 0.0), Vector3.UP, 0.4, 0.12, 0.12, 14, Color.WHITE)
	return kit.commit()


## Two copper tesla rings with brass studs (they spin round the intake).
static func _plasma_rings() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.7
	for ring: int in 2:
		var y: float = -0.04 + float(ring) * 0.1
		var r: float = 0.28 - float(ring) * 0.05
		kit.torus(Vector3(0.0, y, 0.0), Vector3.UP, r, 0.022, 18, 4, COPPER)
		for k: int in 4:
			var a: float = TAU * float(k) / 4.0 + float(ring) * 0.6
			kit.ellipsoid(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.035, 0.035, 0.035), 3, 6, BRASS)
	return kit.commit()


# --- Tier 5: the Black Hole Recycler -----------------------------------------------------
## A tiny swirling black hole held in a brass cradle, with gyroscope rings
## turning round it. Trash gets stretched like spaghetti on its way in.

static func _black_hole_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.3
	kit.frustum(Vector3.ZERO, Vector3.UP, 0.2, 0.4, 0.32, 8, VOID_PURPLE)
	kit.shininess = 0.8
	kit.torus(Vector3(0.0, 0.2, 0.0), Vector3.UP, 0.32, 0.022, 8, 3, BRASS)
	kit.frustum(Vector3(0.0, 0.2, 0.0), Vector3.UP, 0.22, 0.13, 0.08, 8, BRASS)
	# Three curved brass arms cradle the hole.
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0 + 0.4
		var d := Vector3(cos(a), 0.0, sin(a))
		var p0 := Vector3(0.0, 0.4, 0.0) + d * 0.06
		var p1 := Vector3(0.0, 0.52, 0.0) + d * 0.3
		var p2 := Vector3(0.0, 0.74, 0.0) + d * 0.4
		var p3 := Vector3(0.0, 0.92, 0.0) + d * 0.36
		kit.bar(p0, p1, 0.045, BRASS)
		kit.bar(p1, p2, 0.04, BRASS)
		kit.bar(p2, p3, 0.035, BRASS)
		kit.ellipsoid(p3, Vector3(0.035, 0.035, 0.035), 3, 6, BRASS)
	# A dial panel with hazard stripes on the front of the pedestal.
	kit.shininess = 0.3
	kit.box(Vector3(0.0, 0.11, 0.33), Vector3(0.24, 0.12, 0.02), HAZARD_YELLOW, Basis(Vector3.RIGHT, 0.38))
	for i: int in 4:
		kit.box(Vector3(-0.09 + float(i) * 0.06, 0.11, 0.342), Vector3(0.022, 0.14, 0.004), HAZARD_BLACK,
				Basis(Vector3.RIGHT, 0.38) * Basis(Vector3.BACK, 0.6))
	for x: float in [-0.25, 0.25]:
		kit.frustum(Vector3(x, 0.12, 0.27), Vector3(0.0, 0.4, 1.0), 0.03, 0.04, 0.04, 10, BRASS)
	_chute(kit, Vector3(0.56, 0.16, 0.1), 0.24, 0.15)
	return kit.commit()


## The hole itself (vertex color black) and its accretion disc (white),
## drawn with the black hole shader, around the core's origin.
static func _black_hole_core() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3(0.16, 0.16, 0.16), 8, 14, Color.BLACK)
	var tilt := Basis(Vector3.RIGHT, 0.32)
	var segs: int = 28
	for i: int in segs:
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var in0: Vector3 = tilt * (Vector3(cos(a0), 0.0, sin(a0)) * 0.19)
		var in1: Vector3 = tilt * (Vector3(cos(a1), 0.0, sin(a1)) * 0.19)
		var out0: Vector3 = tilt * (Vector3(cos(a0), 0.0, sin(a0)) * 0.42)
		var out1: Vector3 = tilt * (Vector3(cos(a1), 0.0, sin(a1)) * 0.42)
		var up: Vector3 = tilt * Vector3.UP
		kit.quad(in0, in1, out1, out0, Color.WHITE, up)
		kit.quad(in0, out0, out1, in1, Color.WHITE, -up)
	return kit.commit()


## Two brass gyroscope rings (they turn round the hole on a tilted axle).
static func _black_hole_rings() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.85
	kit.torus(Vector3.ZERO, Vector3.BACK, 0.5, 0.02, 24, 4, BRASS)
	kit.torus(Vector3.ZERO, Vector3.RIGHT, 0.46, 0.018, 24, 4, BRASS)
	for k: int in 4:
		var a: float = TAU * float(k) / 4.0
		kit.ellipsoid(Vector3(cos(a) * 0.5, sin(a) * 0.5, 0.0), Vector3(0.03, 0.03, 0.03), 3, 6, KNOB_RED)
	return kit.commit()
