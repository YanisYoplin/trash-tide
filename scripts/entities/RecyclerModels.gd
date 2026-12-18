class_name RecyclerModels
extends RefCounted
## Original, procedurally built recycler machines (spec section 8.1).
##
## Conventions: the machine stands on y = 0, its glowing porthole faces +Z
## (toward the stern, where the camera usually is), the coin chute is on +X.
## Each model has two parts: the toon-shaded body, and the glowing core
## (built around its own origin so the core shader can swirl around it).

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
		_:
			push_warning("RecyclerModels: unknown model '%s', using the Rusty Compactor." % model_id)
			return _rusty_body()


## (Every recycler shares the porthole core for now; later models get their own.)
static func build_core(_model_id: StringName) -> ArrayMesh:
	return _rusty_core()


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
