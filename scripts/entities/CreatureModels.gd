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


## A bottlenose-style dolphin, about 2.4 m long (original design).
static func dolphin() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.6
	kit.ellipsoid(Vector3.ZERO, Vector3(0.26, 0.3, 0.95), 7, 12, DOLPHIN)
	kit.ellipsoid(Vector3(0.0, -0.11, -0.05), Vector3(0.21, 0.2, 0.8), 6, 12, DOLPHIN_BELLY)
	kit.ellipsoid(Vector3(0.0, 0.02, 0.85), Vector3(0.13, 0.16, 0.5), 5, 10, DOLPHIN)
	kit.ellipsoid(Vector3(0.0, 0.06, -0.76), Vector3(0.2, 0.2, 0.26), 5, 10, DOLPHIN)
	kit.frustum(Vector3(0.0, -0.05, -0.92), Vector3(0.0, -0.1, -1.0), 0.26, 0.09, 0.05, 8, DOLPHIN_BELLY)
	kit.shininess = 0.0
	_fin(kit, Vector3(0.0, 0.24, -0.08), Vector3(0.0, 0.58, 0.24), Vector3(0.0, 0.26, 0.36), DOLPHIN_DARK, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		kit.ellipsoid(Vector3(s * 0.3, -0.14, -0.35), Vector3(0.2, 0.03, 0.08), 3, 7, DOLPHIN_DARK,
				Basis(Vector3.BACK, s * 0.4) * Basis(Vector3.UP, -s * 0.5))
		_fin(kit, Vector3(0.0, 0.02, 1.22), Vector3(s * 0.42, 0.02, 1.46), Vector3(s * 0.08, 0.02, 1.36),
				DOLPHIN_DARK, Vector3.UP)
		kit.disc(Vector3(s * 0.19, 0.06, -0.63), Vector3(s, 0.15, -0.3).normalized(), 0.035, 8, EYE_DARK)
	return kit.commit()


## An orca, about 5 m long: black and white, tall back fin.
static func orca() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.7
	kit.ellipsoid(Vector3.ZERO, Vector3(0.6, 0.68, 2.1), 7, 12, ORCA_BLACK)
	kit.ellipsoid(Vector3(0.0, 0.02, 1.9), Vector3(0.3, 0.36, 1.1), 5, 10, ORCA_BLACK)
	kit.ellipsoid(Vector3(0.0, -0.06, -1.75), Vector3(0.48, 0.5, 0.6), 6, 10, ORCA_BLACK)
	kit.shininess = 0.0
	kit.ellipsoid(Vector3(0.0, -0.3, -0.6), Vector3(0.46, 0.38, 1.5), 6, 10, ORCA_WHITE)
	kit.ellipsoid(Vector3(0.0, 0.42, 0.55), Vector3(0.42, 0.28, 0.42), 4, 8, ORCA_SADDLE)
	_fin(kit, Vector3(0.0, 0.5, -0.25), Vector3(0.0, 1.75, 0.1), Vector3(0.0, 0.55, 0.6), ORCA_BLACK, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		kit.ellipsoid(Vector3(s * 0.4, 0.18, -1.45), Vector3(0.12, 0.13, 0.3), 4, 8, ORCA_WHITE)
		kit.ellipsoid(Vector3(s * 0.66, -0.4, -0.9), Vector3(0.45, 0.06, 0.24), 3, 8, ORCA_BLACK,
				Basis(Vector3.BACK, s * 0.45))
		_fin(kit, Vector3(0.0, 0.02, 2.75), Vector3(s * 0.95, 0.02, 3.3), Vector3(s * 0.2, 0.02, 3.05),
				ORCA_BLACK, Vector3.UP)
	return kit.commit()


## A humpback whale, about 12 m long, with its huge white flippers.
static func whale() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.5
	kit.ellipsoid(Vector3.ZERO, Vector3(1.35, 1.4, 4.8), 8, 14, WHALE, Basis.IDENTITY, 0.02, 3)
	kit.ellipsoid(Vector3(0.0, 0.1, 4.4), Vector3(0.65, 0.75, 2.2), 6, 12, WHALE)
	kit.ellipsoid(Vector3(0.0, -0.15, -4.0), Vector3(1.05, 0.8, 1.6), 6, 12, WHALE)
	kit.shininess = 0.0
	kit.ellipsoid(Vector3(0.0, -0.62, -1.6), Vector3(1.02, 0.72, 3.4), 6, 12, WHALE_BELLY)
	for i: int in 5:
		var x: float = (float(i) - 2.0) * 0.32
		kit.box(Vector3(x, -1.3, -1.6), Vector3(0.06, 0.04, 4.6), WHALE_GROOVE)
	for p: Vector3 in [Vector3(0.0, 0.55, -4.4), Vector3(-0.35, 0.45, -4.0), Vector3(0.35, 0.45, -4.0),
			Vector3(-0.25, 0.6, -3.4), Vector3(0.25, 0.6, -3.4)]:
		kit.ellipsoid(p, Vector3(0.12, 0.08, 0.12), 3, 6, WHALE_DARK)
	_fin(kit, Vector3(0.0, 1.2, 1.6), Vector3(0.0, 1.65, 2.2), Vector3(0.0, 1.15, 2.6), WHALE_DARK, Vector3.RIGHT)
	for s: float in [-1.0, 1.0]:
		var fin_rot := Basis(Vector3.BACK, s * 0.55) * Basis(Vector3.UP, -s * 0.45)
		kit.ellipsoid(Vector3(s * 2.4, -0.7, -1.3), Vector3(1.9, 0.14, 0.42), 4, 10, WHALE_BELLY, fin_rot)
		kit.ellipsoid(Vector3(s * 2.35, -0.62, -1.25), Vector3(1.7, 0.1, 0.32), 3, 8, WHALE_DARK, fin_rot)
		kit.disc(Vector3(s * 1.06, 0.05, -3.2), Vector3(s, 0.1, -0.3).normalized(), 0.09, 8, EYE_DARK)
		# Flukes: dark on top, white underneath.
		var root := Vector3(0.0, 0.1, 6.0)
		var tip := Vector3(s * 2.3, 0.15, 7.1)
		var notch := Vector3(s * 0.55, 0.1, 6.75)
		kit.tri(root, tip, notch, WHALE_DARK, Vector3.UP)
		kit.tri(root, tip, notch, WHALE_BELLY, Vector3.DOWN)
	return kit.commit()


## A flat fin with a face on both sides (`side` = which way one face looks).
static func _fin(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, color: Color, side: Vector3) -> void:
	kit.tri(a, b, c, color, side)
	kit.tri(a, b, c, color, -side)
