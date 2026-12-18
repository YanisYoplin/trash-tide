class_name BoatModels
extends RefCounted
## Original, procedurally built boat models (one builder per boat tier).
##
## Conventions: the bow points toward -Z, +Y is up, +X is starboard (right),
## and y = 0 is the calm water line. Everything is built with MeshKit and shares
## ONE toon material. A boat comes in a few parts: the hull (everything that
## never moves) plus the bits that do: the boom and sail (they swing with the
## wind), the masthead pennant (it points downwind) and the rudder + tiller
## (they turn when you steer).


## A boat model in parts. Each moving part's mesh is built around its own
## pivot (boat space), so turning the part's node around Y swings it correctly.
class Parts:
	extends RefCounted
	var hull: ArrayMesh
	var boom: ArrayMesh
	var boom_pivot := Vector3.ZERO
	var pennant: ArrayMesh
	var pennant_pivot := Vector3.ZERO
	var rudder: ArrayMesh
	var rudder_pivot := Vector3.ZERO


# Paint palette (sRGB). Art constants, not gameplay tuning.
const HULL_TEAL := Color("4ea79c")
const HULL_BOTTOM := Color("c4492f")
const HULL_STRIPE := Color("f4e8c9")
const PATCH_ORANGE := Color("ef8d3b")
const PATCH_YELLOW := Color("f1c84c")
const GUNWALE := Color("fff6e0")
const DECK_A := Color("c98d53")
const DECK_B := Color("b27844")
const INTERIOR := Color("8f5b35")
const SEAT := Color("d29c62")
const WOOD_DARK := Color("7d4e2b")
const SAIL := Color("fbf3de")
const SAIL_PATCH := Color("e7b679")
const SAIL_PATCH_BLUE := Color("8fc3ec")
const SAIL_SEAM := Color("e9dcc0")
const FLAG_RED := Color("ea4430")
const FLAG_YELLOW := Color("ffd447")
const ROPE := Color("dfb873")
const TIN := Color("aac0d0")
const TIN_DARK := Color("536779")
const OAR := Color("c18d57")
const TAPE := Color("ddd8cc")
const KNOB := Color("f3c94b")

## Leaky Dinghy hull stations, bow to stern: (z, half width, gunwale height, keel height).
const DINGHY_STATIONS: Array[Vector4] = [
	Vector4(-1.78, 0.05, 0.64, 0.12),
	Vector4(-1.45, 0.38, 0.53, -0.10),
	Vector4(-0.95, 0.61, 0.46, -0.21),
	Vector4(-0.30, 0.72, 0.42, -0.26),
	Vector4(0.40, 0.74, 0.41, -0.26),
	Vector4(1.05, 0.68, 0.43, -0.23),
	Vector4(1.55, 0.58, 0.47, -0.15),
]
const DECK_Y: float = 0.07
const WALL: float = 0.06
const RIM_H: float = 0.035
## Leaky Dinghy rig: where the mast stands, how long the boom is (it ends
## before the Recycler, so it can swing right across the boat), and where
## the rudder post is.
const MAST_Z: float = -0.62
const BOOM_LENGTH: float = 1.12
const BOOM_HEIGHT: float = 0.7
const PENNANT_HEIGHT: float = 2.47
const RUDDER_Z: float = 1.6


static func build(model_id: StringName) -> Parts:
	match model_id:
		&"leaky_dinghy":
			return _leaky_dinghy()
	push_warning("BoatModels: unknown model '%s', using the Leaky Dinghy." % model_id)
	return _leaky_dinghy()


# =============================================================================
# Tier 1: the Leaky Dinghy. Beat-up, patched, lovable.
# =============================================================================

static func _leaky_dinghy() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_dinghy_hull(kit)
	_dinghy_interior(kit)
	_dinghy_mast(kit)
	_dinghy_props(kit)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, MAST_Z)
	parts.boom = _dinghy_boom()
	parts.pennant_pivot = Vector3(0.0, PENNANT_HEIGHT, MAST_Z)
	parts.pennant = _dinghy_pennant()
	parts.rudder_pivot = Vector3(0.0, 0.0, RUDDER_Z)
	parts.rudder = _dinghy_rudder()
	return parts


## One cross-section of the hull: 7 points from port gunwale, round the keel, to starboard gunwale.
static func _ring(st: Vector4) -> PackedVector3Array:
	var z: float = st.x
	var hw: float = st.y
	var top: float = st.z
	var keel: float = st.w
	var y1: float = lerpf(top, keel, 0.38)
	var y2: float = lerpf(top, keel, 0.78)
	return PackedVector3Array([
		Vector3(-hw, top, z), Vector3(-hw * 0.97, y1, z), Vector3(-hw * 0.74, y2, z),
		Vector3(0.0, keel, z),
		Vector3(hw * 0.74, y2, z), Vector3(hw * 0.97, y1, z), Vector3(hw, top, z),
	])


static func _hull_color(station: int, segment: int) -> Color:
	# Mismatched patch planks: the "leaky" part of the Leaky Dinghy.
	if station == 3 and segment == 1:
		return PATCH_ORANGE
	if station == 1 and segment == 4:
		return PATCH_YELLOW
	match segment:
		0, 5:
			return HULL_STRIPE
		1, 4:
			return HULL_TEAL
	return HULL_BOTTOM


static func _dinghy_hull(kit: MeshKit) -> void:
	var rings: Array[PackedVector3Array] = []
	for st: Vector4 in DINGHY_STATIONS:
		rings.append(_ring(st))
	kit.shininess = 0.25 # a little varnish shine
	for i: int in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var mid_y: float = (DINGHY_STATIONS[i].z + DINGHY_STATIONS[i].w) * 0.5
		for j: int in r0.size() - 1:
			var a: Vector3 = r0[j]
			var b: Vector3 = r0[j + 1]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r1[j]
			var centroid: Vector3 = (a + b + c + d) * 0.25
			var outward: Vector3 = centroid - Vector3(0.0, mid_y, centroid.z)
			kit.quad(a, b, c, d, _hull_color(i, j), outward)
	# Bow cap and flat transom (stern panel).
	var bow: PackedVector3Array = rings[0]
	var stern: PackedVector3Array = rings[rings.size() - 1]
	var bow_c := Vector3(0.0, (DINGHY_STATIONS[0].z + DINGHY_STATIONS[0].w) * 0.5, DINGHY_STATIONS[0].x)
	var last: Vector4 = DINGHY_STATIONS[DINGHY_STATIONS.size() - 1]
	var stern_c := Vector3(0.0, (last.z + last.w) * 0.5, last.x)
	for j: int in bow.size() - 1:
		kit.tri(bow_c, bow[j], bow[j + 1], _hull_color(0, j), Vector3.FORWARD)
		kit.tri(stern_c, stern[j], stern[j + 1], _hull_color(-1, j), Vector3.BACK)
	# Close the transom between the two gunwale corners.
	kit.tri(stern_c, stern[stern.size() - 1], stern[0], HULL_STRIPE, Vector3.BACK)
	kit.shininess = 0.0
	# Stem post at the bow, raked forward.
	kit.box(Vector3(0.0, 0.36, -1.8), Vector3(0.07, 0.64, 0.07), GUNWALE,
			Basis(Vector3.RIGHT, deg_to_rad(-14.0)))
	# Gunwale rim: a cream cap running along the top edge of both sides.
	for i: int in DINGHY_STATIONS.size() - 1:
		var s0: Vector4 = DINGHY_STATIONS[i]
		var s1: Vector4 = DINGHY_STATIONS[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var o0 := Vector3(sgn * s0.y, s0.z + RIM_H, s0.x)
			var o1 := Vector3(sgn * s1.y, s1.z + RIM_H, s1.x)
			var in0 := Vector3(sgn * maxf(s0.y - WALL, 0.0), s0.z + RIM_H, s0.x)
			var in1 := Vector3(sgn * maxf(s1.y - WALL, 0.0), s1.z + RIM_H, s1.x)
			kit.quad(o0, o1, in1, in0, GUNWALE, Vector3.UP)
			kit.quad(Vector3(o0.x, s0.z, o0.z), Vector3(o1.x, s1.z, o1.z), o1, o0, GUNWALE,
					Vector3(sgn, 0.0, 0.0))
	# Transom rim.
	kit.box(Vector3(0.0, last.z + RIM_H * 0.5, last.x), Vector3(last.y * 2.0, RIM_H, 0.06), GUNWALE)


static func _dinghy_interior(kit: MeshKit) -> void:
	var n: int = DINGHY_STATIONS.size()
	# Inner walls from the rim down to the deck.
	for i: int in n - 1:
		var s0: Vector4 = DINGHY_STATIONS[i]
		var s1: Vector4 = DINGHY_STATIONS[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var t0 := Vector3(sgn * maxf(s0.y - WALL, 0.0), s0.z + RIM_H, s0.x)
			var t1 := Vector3(sgn * maxf(s1.y - WALL, 0.0), s1.z + RIM_H, s1.x)
			var b0 := Vector3(sgn * _deck_half_width(s0), DECK_Y, s0.x)
			var b1 := Vector3(sgn * _deck_half_width(s1), DECK_Y, s1.x)
			kit.quad(t0, t1, b1, b0, INTERIOR, Vector3(-sgn, 0.3, 0.0))
	# Inside of the transom.
	var last: Vector4 = DINGHY_STATIONS[n - 1]
	var tw: float = maxf(last.y - WALL, 0.0)
	var dw: float = _deck_half_width(last)
	var z: float = last.x - 0.01
	kit.quad(Vector3(-tw, last.z + RIM_H, z), Vector3(tw, last.z + RIM_H, z),
			Vector3(dw, DECK_Y, z), Vector3(-dw, DECK_Y, z), INTERIOR, Vector3.FORWARD)
	# Deck planks: strips that taper toward the bow like real planking.
	var strips: int = 6
	for i: int in n - 1:
		var s0: Vector4 = DINGHY_STATIONS[i]
		var s1: Vector4 = DINGHY_STATIONS[i + 1]
		var w0: float = _deck_half_width(s0)
		var w1: float = _deck_half_width(s1)
		for k: int in strips:
			var f0: float = float(k) / float(strips)
			var f1: float = float(k + 1) / float(strips)
			var a := Vector3(lerpf(-w0, w0, f0), DECK_Y, s0.x)
			var b := Vector3(lerpf(-w0, w0, f1), DECK_Y, s0.x)
			var c := Vector3(lerpf(-w1, w1, f1), DECK_Y, s1.x)
			var d := Vector3(lerpf(-w1, w1, f0), DECK_Y, s1.x)
			kit.quad(a, b, c, d, DECK_A if k % 2 == 0 else DECK_B, Vector3.UP)
	# Two thwarts (seats) on little legs.
	for seat_z: float in [-0.3, 1.05]:
		var hw: float = _hull_half_width_at(seat_z) * 0.95 - WALL
		kit.box(Vector3(0.0, 0.26, seat_z), Vector3(hw * 2.0, 0.05, 0.24), SEAT)
		kit.box(Vector3(0.0, 0.16, seat_z), Vector3(0.08, 0.18, 0.08), WOOD_DARK)


static func _dinghy_mast(kit: MeshKit) -> void:
	# Mast step, mast, gold knob on top.
	kit.box(Vector3(0.0, DECK_Y + 0.05, MAST_Z), Vector3(0.16, 0.1, 0.16), WOOD_DARK)
	kit.frustum(Vector3(0.0, DECK_Y, MAST_Z), Vector3.UP, 2.5, 0.05, 0.038, 6, WOOD_DARK)
	kit.shininess = 0.8
	kit.frustum(Vector3(0.0, DECK_Y + 2.5, MAST_Z), Vector3.UP, 0.07, 0.055, 0.0, 6, KNOB)
	kit.shininess = 0.0
	# A rope collar where the boom meets the mast.
	kit.torus(Vector3(0.0, BOOM_HEIGHT, MAST_Z), Vector3.UP, 0.055, 0.016, 8, 3, ROPE)


## Boom + patched sail, built pointing straight back (+Z) from the mast.
## The sail's middle can billow out sideways in the wind (cloth weights).
static func _dinghy_boom() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, BOOM_HEIGHT, 0.04), Vector3(0.0, 0.02, 1.0), BOOM_LENGTH, 0.035, 0.03, 6, WOOD_DARK)
	# A little rope loop at the boom's end.
	kit.torus(Vector3(0.0, BOOM_HEIGHT + 0.01, BOOM_LENGTH - 0.04), Vector3.FORWARD, 0.045, 0.012, 8, 3, ROPE)
	# Sail corners: tack (A) at the boom/mast, clew (B) at the boom end, head (C) at the masthead.
	var tack := Vector3(0.0, BOOM_HEIGHT + 0.06, 0.06)
	var clew := Vector3(0.0, BOOM_HEIGHT + 0.09, BOOM_LENGTH - 0.03)
	var head := Vector3(0.0, 2.42, 0.06)
	var sail_point := func(s: float, t: float) -> Vector3:
		return tack + (clew - tack) * s * (1.0 - t) + (head - tack) * t
	var sail_color := func(s: float, t: float) -> Color:
		if s > 0.36 and s < 0.62 and t > 0.2 and t < 0.42:
			return SAIL_PATCH
		if s > 0.12 and s < 0.3 and t > 0.55 and t < 0.72:
			return SAIL_PATCH_BLUE
		if absf(t - 0.5) < 0.04:
			return SAIL_SEAM
		return SAIL
	# Billow: zero along the mast and boom (attached), most in the middle.
	var sail_flex := func(s: float, t: float) -> Vector2:
		return Vector2((1.0 - (1.0 - s) * (1.0 - s)) * sin(PI * t), 0.0)
	kit.cloth(sail_point, sail_color, sail_flex, 10, 12, Vector3.RIGHT)
	return kit.commit()


## Two-tone pennant, streaming back (+Z) from the masthead; it flutters.
static func _dinghy_pennant() -> ArrayMesh:
	var kit := MeshKit.new()
	var flag_top := Vector3(0.0, 0.09, 0.0)
	var flag_bottom := Vector3(0.0, -0.09, 0.0)
	var flag_tip := Vector3(0.0, 0.0, 0.62)
	var flag_point := func(s: float, t: float) -> Vector3:
		return flag_top.lerp(flag_bottom, t).lerp(flag_tip, s)
	var flag_color := func(s: float, _t: float) -> Color:
		return FLAG_RED if s < 0.45 else FLAG_YELLOW
	var flag_flex := func(s: float, _t: float) -> Vector2:
		return Vector2(0.0, s)
	kit.cloth(flag_point, flag_color, flag_flex, 7, 2, Vector3.RIGHT)
	return kit.commit()


## Rudder blade (behind the transom) and tiller (pointing forward), built
## around the rudder post. Push the tiller one way, the boat turns the other.
static func _dinghy_rudder() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.06, 0.02), Vector3(0.04, 0.52, 0.22), WOOD_DARK)
	kit.box(Vector3(0.0, 0.5, -0.24), Vector3(0.035, 0.035, 0.5), OAR)
	kit.shininess = 0.6
	kit.box(Vector3(0.0, 0.5, -0.47), Vector3(0.05, 0.05, 0.09), KNOB)
	kit.shininess = 0.0
	return kit.commit()

static func _dinghy_props(kit: MeshKit) -> void:
	# Coiled rope.
	kit.torus(Vector3(0.36, DECK_Y + 0.035, 1.28), Vector3.UP, 0.13, 0.035, 10, 5, ROPE)
	kit.torus(Vector3(0.36, DECK_Y + 0.1, 1.28), Vector3.UP, 0.105, 0.032, 10, 5, ROPE)
	# Tin bucket (shiny), open at the top.
	kit.shininess = 0.85
	kit.frustum(Vector3(-0.36, DECK_Y, 1.22), Vector3.UP, 0.2, 0.085, 0.115, 8, TIN, true, false)
	kit.shininess = 0.0
	kit.disc(Vector3(-0.36, DECK_Y + 0.17, 1.22), Vector3.UP, 0.108, 8, TIN_DARK)
	kit.torus(Vector3(-0.36, DECK_Y + 0.2, 1.22), Vector3.UP, 0.115, 0.012, 8, 3, TIN_DARK)
	# Oar resting across the seats.
	var oar_rot := Basis(Vector3.UP, deg_to_rad(8.0))
	var oar_c := Vector3(0.3, 0.31, 0.38)
	kit.box(oar_c, Vector3(0.04, 0.04, 1.5), OAR, oar_rot)
	kit.box(oar_c + oar_rot * Vector3(0.0, 0.0, 0.86), Vector3(0.13, 0.016, 0.34), OAR, oar_rot)
	# Duct-tape "X" over a leak on the starboard side.
	var tape_c := Vector3(_hull_half_width_at(0.05) * 0.985 + 0.004, 0.25, 0.05)
	for ang: float in [35.0, -35.0]:
		kit.box(tape_c, Vector3(0.012, 0.05, 0.28), TAPE, Basis(Vector3.RIGHT, deg_to_rad(ang)))


static func _deck_half_width(st: Vector4) -> float:
	return maxf(st.y * 0.93 - WALL, 0.02)


## Hull half width at any z, interpolated between stations.
static func _hull_half_width_at(z: float) -> float:
	for i: int in DINGHY_STATIONS.size() - 1:
		var a: Vector4 = DINGHY_STATIONS[i]
		var b: Vector4 = DINGHY_STATIONS[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / (b.x - a.x))
	return DINGHY_STATIONS[0].y
