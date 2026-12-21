class_name LateGameModels
extends RefCounted
## Original, procedurally built models for the late-game gear (Phase 5):
## the Cleaner Drones, the Sweeper Booms' floats and the Sonar beacons.
## Built with MeshKit like everything else; one toon material each.

const DRONE_WHITE := Color("f4f6f2")
const DRONE_TEAL := Color("2fb5a8")
const DRONE_YELLOW := Color("ffd23f")
const DRONE_DARK := Color("2b3340")
const EYE_GLASS := Color("1d2b4a")
const EYE_SHINE := Color("ffffff")
const NET_ROPE := Color("e9dcb8")
const NET_SHADE := Color("b59c6a")
const FLOAT_ORANGE := Color("ff8a2b")
const FLOAT_YELLOW := Color("ffd447")
const SKIRT := Color("2c6e8f")
const STEEL := Color("b8c6d1")
const FLAG_GREEN := Color("4cc46a")
const BEACON_RED := Color("ff4a3a")
const BEACON_WHITE := Color("fbf7ee")

## Rotor hubs on a drone (drone space).
const ROTOR_SPOTS: Array[Vector3] = [
	Vector3(0.3, 0.07, -0.3), Vector3(-0.3, 0.07, -0.3),
	Vector3(0.3, 0.07, 0.3), Vector3(-0.3, 0.07, 0.3),
]
## Where the net bag hangs (drone space).
const BAG_HANG := Vector3(0.0, -0.2, 0.0)
## How long one boom float is (m) and how high it rides.
const FLOAT_LENGTH: float = 0.5


## A friendly cleaning drone: a round white pod with a teal belly band, one
## big glassy eye looking ahead (-Z), four arms out to rotor rings and a
## little hook underneath.
static func drone_body() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.35
	kit.ellipsoid(Vector3.ZERO, Vector3(0.2, 0.13, 0.22), 6, 12, DRONE_WHITE)
	kit.torus(Vector3(0.0, -0.01, 0.0), Vector3.UP, 0.2, 0.03, 14, 4, DRONE_TEAL)
	kit.ellipsoid(Vector3(0.0, 0.11, 0.02), Vector3(0.08, 0.04, 0.08), 3, 8, DRONE_YELLOW)
	# The eye.
	kit.shininess = 0.9
	kit.ellipsoid(Vector3(0.0, 0.02, -0.17), Vector3(0.085, 0.085, 0.06), 4, 10, EYE_GLASS)
	kit.ellipsoid(Vector3(0.03, 0.05, -0.22), Vector3(0.022, 0.022, 0.012), 3, 6, EYE_SHINE)
	kit.shininess = 0.2
	# Arms and rotor rings.
	for spot: Vector3 in ROTOR_SPOTS:
		kit.bar(Vector3(spot.x * 0.4, 0.03, spot.z * 0.4), spot + Vector3(0.0, -0.02, 0.0), 0.035, DRONE_DARK)
		kit.torus(spot, Vector3.UP, 0.13, 0.018, 12, 3, DRONE_TEAL)
		kit.frustum(spot + Vector3(0.0, -0.04, 0.0), Vector3.UP, 0.05, 0.03, 0.025, 6, DRONE_DARK)
	# Skids and the hook.
	for sx: float in [-1.0, 1.0]:
		kit.bar(Vector3(sx * 0.1, -0.1, -0.08), Vector3(sx * 0.13, -0.18, -0.1), 0.02, DRONE_DARK)
		kit.bar(Vector3(sx * 0.1, -0.1, 0.08), Vector3(sx * 0.13, -0.18, 0.1), 0.02, DRONE_DARK)
		kit.bar(Vector3(sx * 0.13, -0.18, -0.14), Vector3(sx * 0.13, -0.18, 0.14), 0.022, DRONE_YELLOW)
	kit.torus(Vector3(0.0, -0.15, 0.0), Vector3.RIGHT, 0.03, 0.01, 8, 3, STEEL)
	return kit.commit()


## A two-blade propeller around its hub (spins around Y).
static func drone_rotor() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3.ZERO, Vector3(0.24, 0.008, 0.035), DRONE_DARK, Basis(Vector3.RIGHT, 0.2))
	kit.box(Vector3(0.11, 0.004, 0.0), Vector3(0.03, 0.01, 0.04), DRONE_YELLOW)
	kit.box(Vector3(-0.11, 0.004, 0.0), Vector3(0.03, 0.01, 0.04), DRONE_YELLOW)
	return kit.commit()


## A bulging net bag of trash (scaled by how much is in it). Origin = the
## knot at the top, which hangs on the drone's hook.
static func drone_bag() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3(0.0, -0.16, 0.0), Vector3(0.15, 0.14, 0.15), 5, 9, NET_SHADE, Basis.IDENTITY, 0.12, 3)
	# Net cords over it.
	for k: int in 6:
		var a: float = TAU * float(k) / 6.0
		var d := Vector3(cos(a), 0.0, sin(a))
		kit.bar(Vector3(0.0, 0.0, 0.0), d * 0.15 + Vector3(0.0, -0.14, 0.0), 0.012, NET_ROPE)
		kit.bar(d * 0.15 + Vector3(0.0, -0.14, 0.0), Vector3(0.0, -0.3, 0.0), 0.012, NET_ROPE)
	kit.torus(Vector3(0.0, -0.14, 0.0), Vector3.UP, 0.152, 0.01, 12, 3, NET_ROPE)
	kit.ellipsoid(Vector3.ZERO, Vector3(0.03, 0.03, 0.03), 3, 6, NET_ROPE)
	return kit.commit()


## One link of a sweeper boom: a fat orange float along X (FLOAT_LENGTH long),
## a dark skirt hanging under it and a chain stub joining the next float.
static func boom_float() -> ArrayMesh:
	var kit := MeshKit.new()
	var half: float = FLOAT_LENGTH * 0.5 - 0.03
	kit.shininess = 0.3
	kit.lathe(Vector3(-half, 0.08, 0.0), Vector3.RIGHT,
			PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.1, 0.05), Vector2(0.11, half), Vector2(0.1, half * 2.0 - 0.05), Vector2(0.05, half * 2.0)]),
			10, PackedColorArray([FLOAT_ORANGE, FLOAT_ORANGE, FLOAT_ORANGE, FLOAT_ORANGE]))
	kit.torus(Vector3(0.0, 0.08, 0.0), Vector3.RIGHT, 0.112, 0.012, 10, 3, FLOAT_YELLOW)
	kit.shininess = 0.0
	kit.box(Vector3(0.0, -0.06, 0.0), Vector3(FLOAT_LENGTH - 0.04, 0.2, 0.02), SKIRT)
	kit.bar(Vector3(half, 0.08, 0.0), Vector3(half + 0.06, 0.08, 0.0), 0.03, STEEL)
	return kit.commit()


## The buoy at the far end of a boom: a striped float with a little green flag.
static func boom_tip() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.3
	kit.lathe(Vector3(0.0, -0.1, 0.0), Vector3.UP,
			PackedVector2Array([Vector2(0.06, 0.0), Vector2(0.2, 0.08), Vector2(0.22, 0.2), Vector2(0.18, 0.32), Vector2(0.05, 0.36)]),
			10, PackedColorArray([FLOAT_YELLOW, FLOAT_ORANGE, FLOAT_YELLOW, FLOAT_ORANGE]))
	kit.shininess = 0.0
	kit.bar(Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.9, 0.0), 0.025, STEEL)
	kit.cloth(func(s: float, t: float) -> Vector3: return Vector3(0.0, 0.88 - t * 0.2, 0.0).lerp(Vector3(0.0, 0.78, 0.3), s * (1.0 - t * 0.5)),
			func(_s: float, _t: float) -> Color: return FLAG_GREEN,
			func(s: float, _t: float) -> Vector2: return Vector2(0.0, s), 4, 2, Vector3.RIGHT)
	return kit.commit()


## A depth charge: a fat yellow barrel (along Y, 0.44 m tall, centred) with
## dark hazard bands and a red fuse cap.
static func depth_charge() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.35
	var profile := PackedVector2Array([Vector2(0.08, -0.22), Vector2(0.17, -0.2), Vector2(0.18, -0.12),
			Vector2(0.18, -0.07), Vector2(0.18, 0.07), Vector2(0.18, 0.12), Vector2(0.17, 0.2), Vector2(0.08, 0.22)])
	var cols := PackedColorArray()
	for k: int in profile.size():
		cols.append(DRONE_DARK if k == 2 or k == 5 else FLOAT_YELLOW)
	kit.lathe(Vector3.ZERO, Vector3.UP, profile, 12, cols)
	kit.torus(Vector3(0.0, -0.21, 0.0), Vector3.UP, 0.17, 0.018, 12, 3, DRONE_DARK)
	kit.torus(Vector3(0.0, 0.21, 0.0), Vector3.UP, 0.17, 0.018, 12, 3, DRONE_DARK)
	kit.frustum(Vector3(0.0, 0.21, 0.0), Vector3.UP, 0.07, 0.06, 0.04, 8, BEACON_RED)
	kit.shininess = 0.0
	return kit.commit()


## A Depth Charge Rack for the starboard rail (mirror it for port): a steel
## base, a stubby launcher tube tipped out over the side (+X) and two spare
## barrels lying in a cradle behind it.
static func charge_rack() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.2
	kit.box(Vector3(0.0, 0.03, 0.0), Vector3(0.5, 0.06, 0.62), STEEL)
	var tilt := Vector3(0.62, 0.78, 0.0).normalized()
	kit.bar(Vector3(-0.1, 0.06, 0.0), Vector3(0.02, 0.3, 0.0), 0.05, DRONE_DARK)
	kit.frustum(Vector3(-0.02, 0.18, 0.0), tilt, 0.5, 0.15, 0.13, 10, DRONE_DARK, true, false)
	kit.torus(Vector3(-0.02, 0.18, 0.0) + tilt * 0.48, tilt, 0.135, 0.025, 10, 3, FLOAT_ORANGE)
	for k: int in 2:
		var c := Vector3(-0.2 + 0.26 * float(k), 0.2, 0.18)
		kit.frustum(c - Vector3(0.0, 0.0, 0.18), Vector3.BACK, 0.36, 0.13, 0.13, 10, FLOAT_YELLOW)
		kit.torus(c, Vector3.BACK, 0.13, 0.015, 10, 3, DRONE_DARK)
	kit.bar(Vector3(-0.22, 0.06, 0.08), Vector3(-0.22, 0.14, 0.28), 0.03, STEEL)
	kit.bar(Vector3(0.18, 0.06, 0.08), Vector3(0.18, 0.14, 0.28), 0.03, STEEL)
	kit.shininess = 0.0
	return kit.commit()


## The white water column a depth charge throws up: unit height (y 0..1),
## unit radius at the base, bulging into a frothy crown at the top.
static func geyser() -> ArrayMesh:
	var kit := MeshKit.new()
	var foam := Color("f4fbff")
	var shade := Color("cfe9f7")
	var profile := PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.62, 0.12), Vector2(0.42, 0.35),
			Vector2(0.34, 0.6), Vector2(0.46, 0.8), Vector2(0.52, 0.9), Vector2(0.3, 1.0), Vector2(0.0, 1.04)])
	kit.lathe(Vector3.ZERO, Vector3.UP, profile, 14,
			PackedColorArray([shade, foam, foam, foam, foam, foam, foam, foam]), false, false)
	for k: int in 7:
		var ang: float = TAU * float(k) / 7.0
		var out := Vector3(cos(ang), 0.0, sin(ang))
		kit.ellipsoid(out * 0.42 + Vector3.UP * 0.86, Vector3(0.16, 0.14, 0.16), 3, 6, foam)
	return kit.commit()


## A Sonar beacon: a red-and-white striped buoy with a lamp on top

## (the light beam above it is a separate glow mesh).
static func beacon() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.3
	var profile := PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.42, 0.15), Vector2(0.45, 0.35),
			Vector2(0.3, 0.7), Vector2(0.24, 1.1), Vector2(0.2, 1.5)])
	kit.lathe(Vector3(0.0, -0.3, 0.0), Vector3.UP, profile, 12,
			PackedColorArray([BEACON_RED, BEACON_WHITE, BEACON_RED, BEACON_WHITE, BEACON_RED]))
	kit.shininess = 0.8
	kit.torus(Vector3(0.0, 1.22, 0.0), Vector3.UP, 0.24, 0.025, 12, 3, FLOAT_YELLOW)
	kit.ellipsoid(Vector3(0.0, 1.32, 0.0), Vector3(0.14, 0.16, 0.14), 4, 8, FLOAT_YELLOW)
	kit.shininess = 0.0
	return kit.commit()
