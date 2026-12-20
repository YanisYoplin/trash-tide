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
	## The tiller's knob, seen from the rudder pivot (the Deckhand holds it).
	var tiller_handle := Vector3.ZERO
	## Parts that just keep turning (a radar, wind turbines, the uplink dish):
	## each mesh is built around its own pivot and turns around its axis at
	## its speed (turns per second).
	var spinners: Array[ArrayMesh] = []
	var spinner_pivots := PackedVector3Array()
	var spinner_axes := PackedVector3Array()
	var spinner_speeds := PackedFloat32Array()

	func add_spinner(mesh: ArrayMesh, pivot: Vector3, axis: Vector3, turns_per_second: float) -> void:
		spinners.append(mesh)
		spinner_pivots.append(pivot)
		spinner_axes.append(axis.normalized())
		spinner_speeds.append(turns_per_second)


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
		&"fishing_skiff":
			return _fishing_skiff()
		&"trawler":
			return _trawler()
		&"cleanup_barge":
			return _cleanup_barge()
		&"eco_galleon":
			return _eco_galleon()
		&"mothership":
			return _mothership()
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
	parts.tiller_handle = Vector3(0.0, 0.5, -0.45)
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
	_hull(kit, DINGHY_STATIONS, _hull_color, GUNWALE)
	# Stem post at the bow, raked forward.
	kit.box(Vector3(0.0, 0.36, -1.8), Vector3(0.07, 0.64, 0.07), GUNWALE,
			Basis(Vector3.RIGHT, deg_to_rad(-14.0)))


## Any hull from its stations (bow to stern): planks painted by
## `paint(station, segment) -> Color` (station -1 = the transom), plus a rim
## capping the top edge in `rim`.
static func _hull(kit: MeshKit, stations: Array[Vector4], paint: Callable, rim: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for st: Vector4 in stations:
		rings.append(_ring(st))
	kit.shininess = 0.25 # a little varnish shine
	for i: int in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var mid_y: float = (stations[i].z + stations[i].w) * 0.5
		for j: int in r0.size() - 1:
			var a: Vector3 = r0[j]
			var b: Vector3 = r0[j + 1]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r1[j]
			var centroid: Vector3 = (a + b + c + d) * 0.25
			var outward: Vector3 = centroid - Vector3(0.0, mid_y, centroid.z)
			kit.quad(a, b, c, d, paint.call(i, j), outward)
	# Bow cap and flat transom (stern panel).
	var bow: PackedVector3Array = rings[0]
	var stern: PackedVector3Array = rings[rings.size() - 1]
	var bow_c := Vector3(0.0, (stations[0].z + stations[0].w) * 0.5, stations[0].x)
	var last: Vector4 = stations[stations.size() - 1]
	var stern_c := Vector3(0.0, (last.z + last.w) * 0.5, last.x)
	for j: int in bow.size() - 1:
		kit.tri(bow_c, bow[j], bow[j + 1], paint.call(0, j), Vector3.FORWARD)
		kit.tri(stern_c, stern[j], stern[j + 1], paint.call(-1, j), Vector3.BACK)
	# Close the transom between the two gunwale corners.
	kit.tri(stern_c, stern[stern.size() - 1], stern[0], paint.call(-1, 0), Vector3.BACK)
	kit.shininess = 0.0
	# Gunwale rim: a cap running along the top edge of both sides.
	for i: int in stations.size() - 1:
		var s0: Vector4 = stations[i]
		var s1: Vector4 = stations[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var o0 := Vector3(sgn * s0.y, s0.z + RIM_H, s0.x)
			var o1 := Vector3(sgn * s1.y, s1.z + RIM_H, s1.x)
			var in0 := Vector3(sgn * maxf(s0.y - WALL, 0.0), s0.z + RIM_H, s0.x)
			var in1 := Vector3(sgn * maxf(s1.y - WALL, 0.0), s1.z + RIM_H, s1.x)
			kit.quad(o0, o1, in1, in0, rim, Vector3.UP)
			kit.quad(Vector3(o0.x, s0.z, o0.z), Vector3(o1.x, s1.z, o1.z), o1, o0, rim,
					Vector3(sgn, 0.0, 0.0))
	# Transom rim.
	kit.box(Vector3(0.0, last.z + RIM_H * 0.5, last.x), Vector3(last.y * 2.0, RIM_H, 0.06), rim)


static func _dinghy_interior(kit: MeshKit) -> void:
	_interior(kit, DINGHY_STATIONS, DECK_Y, 6, INTERIOR, DECK_A, DECK_B)
	# Two thwarts (seats) on little legs.
	for seat_z: float in [-0.3, 1.05]:
		var hw: float = _half_width_at(DINGHY_STATIONS, seat_z) * 0.95 - WALL
		kit.box(Vector3(0.0, 0.26, seat_z), Vector3(hw * 2.0, 0.05, 0.24), SEAT)
		kit.box(Vector3(0.0, 0.16, seat_z), Vector3(0.08, 0.18, 0.08), WOOD_DARK)


## Inside walls, the inside of the transom and a planked deck at `deck_y`.
static func _interior(kit: MeshKit, stations: Array[Vector4], deck_y: float, strips: int,
		inner: Color, deck_a: Color, deck_b: Color) -> void:
	var n: int = stations.size()
	# Inner walls from the rim down to the deck.
	for i: int in n - 1:
		var s0: Vector4 = stations[i]
		var s1: Vector4 = stations[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var t0 := Vector3(sgn * maxf(s0.y - WALL, 0.0), s0.z + RIM_H, s0.x)
			var t1 := Vector3(sgn * maxf(s1.y - WALL, 0.0), s1.z + RIM_H, s1.x)
			var b0 := Vector3(sgn * _deck_half_width(s0), deck_y, s0.x)
			var b1 := Vector3(sgn * _deck_half_width(s1), deck_y, s1.x)
			kit.quad(t0, t1, b1, b0, inner, Vector3(-sgn, 0.3, 0.0))
	# Inside of the transom.
	var last: Vector4 = stations[n - 1]
	var tw: float = maxf(last.y - WALL, 0.0)
	var dw: float = _deck_half_width(last)
	var z: float = last.x - 0.01
	kit.quad(Vector3(-tw, last.z + RIM_H, z), Vector3(tw, last.z + RIM_H, z),
			Vector3(dw, deck_y, z), Vector3(-dw, deck_y, z), inner, Vector3.FORWARD)
	# Deck planks: strips that taper toward the bow like real planking.
	for i: int in n - 1:
		var s0: Vector4 = stations[i]
		var s1: Vector4 = stations[i + 1]
		var w0: float = _deck_half_width(s0)
		var w1: float = _deck_half_width(s1)
		for k: int in strips:
			var f0: float = float(k) / float(strips)
			var f1: float = float(k + 1) / float(strips)
			var a := Vector3(lerpf(-w0, w0, f0), deck_y, s0.x)
			var b := Vector3(lerpf(-w0, w0, f1), deck_y, s0.x)
			var c := Vector3(lerpf(-w1, w1, f1), deck_y, s1.x)
			var d := Vector3(lerpf(-w1, w1, f0), deck_y, s1.x)
			kit.quad(a, b, c, d, deck_a if k % 2 == 0 else deck_b, Vector3.UP)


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
	var tape_c := Vector3(_half_width_at(DINGHY_STATIONS, 0.05) * 0.985 + 0.004, 0.25, 0.05)
	for ang: float in [35.0, -35.0]:
		kit.box(tape_c, Vector3(0.012, 0.05, 0.28), TAPE, Basis(Vector3.RIGHT, deg_to_rad(ang)))


static func _deck_half_width(st: Vector4) -> float:
	return maxf(st.y * 0.93 - WALL, 0.02)


## Hull half width at any z, interpolated between stations.
static func _half_width_at(stations: Array[Vector4], z: float) -> float:
	for i: int in stations.size() - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / (b.x - a.x))
	return stations[0].y


## Gunwale height at any z, interpolated between stations.
## Spots where seagulls like to sit (boat space): the bow tip, both rails,
## the stern, and the cabin roof on the Trawler (Phase 4 wildlife).
static func perches(model_id: StringName) -> PackedVector3Array:
	var stations: Array[Vector4] = DINGHY_STATIONS
	var rail_extra: float = 0.0
	match model_id:
		&"fishing_skiff":
			stations = SKIFF_STATIONS
		&"trawler":
			stations = TRAWLER_STATIONS
			rail_extra = 0.38 # they sit on the yellow railing
		&"cleanup_barge":
			stations = BARGE_STATIONS
			rail_extra = 0.36
		&"eco_galleon":
			stations = GALLEON_STATIONS
		&"mothership":
			stations = MOTHER_STATIONS
			rail_extra = 0.4
	var out := PackedVector3Array()
	var bow: Vector4 = stations[0]
	out.append(Vector3(0.0, bow.z + RIM_H, bow.x + 0.1))
	var side: Vector4 = stations[2]
	for s: float in [-1.0, 1.0]:
		out.append(Vector3(s * (side.y - WALL * 0.5), side.z + RIM_H + rail_extra, side.x))
	var aft: Vector4 = stations[stations.size() - 2]
	out.append(Vector3(aft.y - WALL * 0.5, aft.z + RIM_H + rail_extra, aft.x))
	match model_id:
		&"trawler":
			out.append(Vector3(0.0, HOUSE_ROOF, (HOUSE_FRONT + HOUSE_BACK) * 0.5))
		&"cleanup_barge":
			out.append(Vector3(-0.6, BARGE_HOUSE_ROOF + 0.06, -2.9))
		&"eco_galleon":
			out.append(Vector3(0.0, GALLEON_DECK_Y + 7.6 + 0.1, GALLEON_MAINMAST_Z))
			out.append(Vector3(1.3, GALLEON_DECK_Y + 6.3, GALLEON_FOREMAST_Z - 0.12))
		&"mothership":
			out.append(MOTHER_DOME_CENTER + Vector3(0.0, 0.35 + MOTHER_DOME_RADIUS * 0.85 + 0.1, 0.0))
			out.append(MOTHER_UPLINK + Vector3(0.0, -0.95, 0.0))
	return out


static func _gunwale_at(stations: Array[Vector4], z: float) -> float:
	for i: int in stations.size() - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.z, b.z, (z - a.x) / (b.x - a.x))
	return stations[0].z


# =============================================================================
# Shared rig pieces (masts, booms with sails, pennants, rudders, deck props)
# =============================================================================

## Mast step, mast, gold knob on top, and a rope collar where the boom meets it.
static func _mast(kit: MeshKit, z: float, base_y: float, height: float, radius: float,
		collar_y: float) -> void:
	kit.box(Vector3(0.0, base_y + 0.05, z), Vector3(radius * 3.2, 0.1, radius * 3.2), WOOD_DARK)
	kit.frustum(Vector3(0.0, base_y, z), Vector3.UP, height, radius, radius * 0.76, 6, WOOD_DARK)
	kit.shininess = 0.8
	kit.frustum(Vector3(0.0, base_y + height, z), Vector3.UP, radius * 1.4, radius * 1.1, 0.0, 6, KNOB)
	kit.shininess = 0.0
	kit.torus(Vector3(0.0, collar_y, z), Vector3.UP, radius * 1.1, radius * 0.32, 8, 3, ROPE)


## A boom with its sail, built pointing straight back (+Z) from the mast.
## `paint(s, t) -> Color` colors the sail: s runs along the boom (0..1), t up
## the mast (0..1). The middle of the sail billows in the wind.
static func _boom_and_sail(boom_y: float, length: float, head_y: float, radius: float,
		paint: Callable) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, boom_y, 0.04), Vector3(0.0, 0.02, 1.0), length, radius, radius * 0.85, 6, WOOD_DARK)
	kit.torus(Vector3(0.0, boom_y + 0.01, length - 0.04), Vector3.FORWARD, radius * 1.3, radius * 0.35, 8, 3, ROPE)
	var tack := Vector3(0.0, boom_y + 0.06, 0.06)
	var clew := Vector3(0.0, boom_y + 0.09, length - 0.03)
	var head := Vector3(0.0, head_y, 0.06)
	var sail_point := func(s: float, t: float) -> Vector3:
		return tack + (clew - tack) * s * (1.0 - t) + (head - tack) * t
	var sail_flex := func(s: float, t: float) -> Vector2:
		return Vector2((1.0 - (1.0 - s) * (1.0 - s)) * sin(PI * t), 0.0)
	kit.cloth(sail_point, paint, sail_flex, 10, 12, Vector3.RIGHT)
	return kit.commit()


## A two-color pennant streaming back (+Z) from its pivot; it flutters.
static func _pennant(length: float, half_height: float, inner: Color, outer: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var top := Vector3(0.0, half_height, 0.0)
	var bottom := Vector3(0.0, -half_height, 0.0)
	var tip := Vector3(0.0, 0.0, length)
	var flag_point := func(s: float, t: float) -> Vector3:
		return top.lerp(bottom, t).lerp(tip, s)
	var flag_color := func(s: float, _t: float) -> Color:
		return inner if s < 0.45 else outer
	var flag_flex := func(s: float, _t: float) -> Vector2:
		return Vector2(0.0, s)
	kit.cloth(flag_point, flag_color, flag_flex, 7, 2, Vector3.RIGHT)
	return kit.commit()


## Rudder blade (behind the transom), its post, and the tiller pointing forward
## at `tiller_y`, built around the rudder post.
static func _rudder(blade: Vector3, blade_y: float, tiller_y: float, tiller_length: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, blade_y, blade.z * 0.1), blade, WOOD_DARK)
	kit.box(Vector3(0.0, (blade_y + blade.y * 0.5 + tiller_y) * 0.5, -0.02),
			Vector3(0.05, tiller_y - blade_y - blade.y * 0.5 + 0.04, 0.05), WOOD_DARK)
	kit.box(Vector3(0.0, tiller_y, -tiller_length * 0.5), Vector3(0.04, 0.04, tiller_length), OAR)
	kit.shininess = 0.6
	kit.box(Vector3(0.0, tiller_y, -tiller_length + 0.03), Vector3(0.06, 0.06, 0.1), KNOB)
	kit.shininess = 0.0
	return kit.commit()


## A fat orange fender hanging over the side on a bit of rope.
static func _fender(kit: MeshKit, stations: Array[Vector4], z: float, side: float, drop: float) -> void:
	var hw: float = _half_width_at(stations, z)
	var top: float = _gunwale_at(stations, z) + RIM_H
	var c := Vector3(side * (hw + 0.07), top - drop, z)
	kit.bar(Vector3(side * (hw - 0.02), top, z), c + Vector3(0.0, 0.14, 0.0), 0.018, ROPE)
	kit.ellipsoid(c, Vector3(0.085, 0.16, 0.085), 4, 7, BUOY_ORANGE)


## A red-and-white life ring facing `axis`.
static func _life_ring(kit: MeshKit, center: Vector3, axis: Vector3, radius: float) -> void:
	var stripes := func(i: int, _j: int) -> Color:
		return RING_RED if posmod(i, 6) < 3 else RING_WHITE
	kit.torus_painted(center, axis, radius, radius * 0.27, 12, 4, stripes)


## A round brass window: frame and glass, facing `normal`.
static func _porthole(kit: MeshKit, center: Vector3, normal: Vector3, radius: float) -> void:
	kit.disc(center + normal * 0.004, normal, radius, 10, GLASS)
	kit.shininess = 0.8
	kit.torus(center + normal * 0.006, normal, radius, radius * 0.22, 10, 3, KNOB)
	kit.shininess = 0.0


## A steel plate with bolts where the Claw Crane goes (it hides under the crane).
static func _crane_plate(kit: MeshKit, at: Vector3) -> void:
	kit.disc(at + Vector3(0.0, 0.006, 0.0), Vector3.UP, 0.37, 12, PLATE)
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		kit.box(at + Vector3(cos(a) * 0.3, 0.018, sin(a) * 0.3), Vector3(0.04, 0.025, 0.04), PLATE_BOLT)


## A wooden crate (fish box), turned a little.
static func _crate(kit: MeshKit, center: Vector3, size: Vector3, color: Color, turn_deg: float) -> void:
	var rot := Basis(Vector3.UP, deg_to_rad(turn_deg))
	kit.box(center, size, color, rot)
	kit.box(center + Vector3(0.0, size.y * 0.5 + 0.004, 0.0), Vector3(size.x * 0.9, 0.012, 0.04), WOOD_DARK, rot)


# =============================================================================
# Tier 2: the Fishing Skiff. Tidy, blue and white, a real little work boat.
# =============================================================================

const SKIFF_WHITE := Color("f7f2e6")
const SKIFF_BLUE := Color("2f74b5")
const SKIFF_NAVY := Color("1f4a7a")
const SKIFF_INNER := Color("dde6ea")
const BUOY_ORANGE := Color("ff8a2b")
const RING_RED := Color("e8402f")
const RING_WHITE := Color("fbf7ee")
const GLASS := Color("35557d")
const PLATE := Color("8f9aa6")
const PLATE_BOLT := Color("5d5a66")
const LOCKER := Color("f4e8c9")

## Fishing Skiff hull stations, bow to stern: (z, half width, gunwale height, keel height).
const SKIFF_STATIONS: Array[Vector4] = [
	Vector4(-2.5, 0.06, 0.86, 0.22),
	Vector4(-2.12, 0.52, 0.72, -0.1),
	Vector4(-1.5, 0.84, 0.6, -0.26),
	Vector4(-0.7, 0.98, 0.53, -0.33),
	Vector4(0.3, 1.0, 0.5, -0.34),
	Vector4(1.3, 0.95, 0.51, -0.3),
	Vector4(2.3, 0.84, 0.55, -0.2),
]
const SKIFF_DECK_Y: float = 0.09
const SKIFF_MAST_Z: float = -1.05
const SKIFF_MAST_HEIGHT: float = 2.95
const SKIFF_BOOM_HEIGHT: float = 0.98
const SKIFF_BOOM_LENGTH: float = 1.25
const SKIFF_PENNANT_HEIGHT: float = 2.94
const SKIFF_RUDDER_Z: float = 2.36
## Where the Claw Crane's plate is (keep in step with fishing_skiff.tres).
const SKIFF_CRANE_MOUNT := Vector3(0.6, 0.09, 0.55)


static func _fishing_skiff() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_hull(kit, SKIFF_STATIONS, _skiff_paint, DECK_A)
	_interior(kit, SKIFF_STATIONS, SKIFF_DECK_Y, 8, SKIFF_INNER, DECK_A, DECK_B)
	kit.box(Vector3(0.0, 0.55, -2.5), Vector3(0.08, 0.66, 0.08), SKIFF_NAVY,
			Basis(Vector3.RIGHT, deg_to_rad(-12.0)))
	_mast(kit, SKIFF_MAST_Z, SKIFF_DECK_Y, SKIFF_MAST_HEIGHT, 0.058, SKIFF_BOOM_HEIGHT)
	_skiff_props(kit)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, SKIFF_MAST_Z)
	var sail := func(_s: float, t: float) -> Color:
		if t < 0.1 or (t > 0.15 and t < 0.22):
			return SKIFF_BLUE
		if t > 0.86:
			return RING_RED
		return SAIL
	parts.boom = _boom_and_sail(SKIFF_BOOM_HEIGHT, SKIFF_BOOM_LENGTH, 2.86, 0.04, sail)
	parts.pennant_pivot = Vector3(0.0, SKIFF_PENNANT_HEIGHT, SKIFF_MAST_Z)
	parts.pennant = _pennant(0.72, 0.1, SKIFF_BLUE, RING_WHITE)
	parts.rudder_pivot = Vector3(0.0, 0.0, SKIFF_RUDDER_Z)
	parts.tiller_handle = Vector3(0.0, 0.7, -0.68)
	parts.rudder = _rudder(Vector3(0.05, 0.66, 0.28), 0.04, 0.7, 0.72)
	return parts


static func _skiff_paint(_station: int, segment: int) -> Color:
	match segment:
		0, 5:
			return SKIFF_WHITE
		1, 4:
			return SKIFF_BLUE
	return HULL_BOTTOM


static func _skiff_props(kit: MeshKit) -> void:
	var deck: float = SKIFF_DECK_Y
	# Bow locker with a blue lid, a brass latch and two portholes facing aft.
	kit.box(Vector3(0.0, deck + 0.24, -1.8), Vector3(0.9, 0.48, 0.66), LOCKER)
	kit.box(Vector3(0.0, deck + 0.5, -1.8), Vector3(0.96, 0.05, 0.72), SKIFF_BLUE)
	kit.shininess = 0.8
	kit.box(Vector3(0.0, deck + 0.42, -1.46), Vector3(0.1, 0.06, 0.03), KNOB)
	kit.shininess = 0.0
	for px: float in [-0.25, 0.25]:
		_porthole(kit, Vector3(px, deck + 0.25, -1.47), Vector3.BACK, 0.075)
	# A life ring hanging on the locker.
	_life_ring(kit, Vector3(0.0, deck + 0.68, -1.4), Vector3.BACK, 0.15)
	# Cooler box (white with a blue lid).
	kit.box(Vector3(-0.55, deck + 0.13, -0.4), Vector3(0.36, 0.26, 0.28), RING_WHITE)
	kit.box(Vector3(-0.55, deck + 0.275, -0.4), Vector3(0.38, 0.04, 0.3), SKIFF_BLUE)
	# Steel plate for the Claw Crane.
	_crane_plate(kit, SKIFF_CRANE_MOUNT)
	# Coiled rope by the stern and a fishing rod holder in each stern corner.
	kit.torus(Vector3(0.5, deck + 0.035, 1.85), Vector3.UP, 0.15, 0.038, 10, 5, ROPE)
	kit.torus(Vector3(0.5, deck + 0.1, 1.85), Vector3.UP, 0.12, 0.034, 10, 5, ROPE)
	for sx: float in [-1.0, 1.0]:
		var base := Vector3(sx * 0.66, 0.56, 2.12)
		kit.bar(base, base + Vector3(sx * 0.12, 0.7, 0.3), 0.02, WOOD_DARK)
		kit.shininess = 0.7
		kit.frustum(base + Vector3(sx * 0.03, 0.17, 0.08), Vector3(sx, 0.0, 0.0), 0.05, 0.035, 0.035, 8, KNOB)
		kit.shininess = 0.0
	# Fenders over the side.
	_fender(kit, SKIFF_STATIONS, 1.45, 1.0, 0.3)
	_fender(kit, SKIFF_STATIONS, -0.25, 1.0, 0.28)
	_fender(kit, SKIFF_STATIONS, 0.75, -1.0, 0.3)
	# Cleats on the rail at the stern.
	for sx: float in [-1.0, 1.0]:
		kit.box(Vector3(sx * 0.62, 0.6, 2.2), Vector3(0.05, 0.03, 0.16), WOOD_DARK)


# =============================================================================
# Tier 3: the Trawler. A chunky workhorse with a deckhouse, a funnel, a
# tanbark (rust-red) sail and a yellow railing all round.
# =============================================================================

const TRAWLER_GREEN := Color("2a7f74")
const TRAWLER_CREAM := Color("f4e8c9")
const TRAWLER_YELLOW := Color("ffcf3f")
const TRAWLER_INNER := Color("c9b48f")
const HOUSE_WHITE := Color("f7f2e6")
const ROOF_RED := Color("d9472f")
const TANBARK := Color("c65a33")
const TANBARK_PATCH := Color("e6a35c")
const FUNNEL_BLACK := Color("2b2a33")
const HATCH := Color("a66b3b")
const DRUM_STEEL := Color("8f9aa6")

## Trawler hull stations, bow to stern: (z, half width, gunwale height, keel height).
## The waist is low (with a see-through railing on top) so you can still see
## the water right next to the hull from the helm.
const TRAWLER_STATIONS: Array[Vector4] = [
	Vector4(-3.6, 0.08, 1.2, 0.35),
	Vector4(-3.15, 0.72, 0.98, -0.1),
	Vector4(-2.4, 1.12, 0.78, -0.36),
	Vector4(-1.3, 1.3, 0.62, -0.46),
	Vector4(0.0, 1.36, 0.56, -0.5),
	Vector4(1.3, 1.34, 0.56, -0.46),
	Vector4(2.4, 1.24, 0.6, -0.36),
	Vector4(3.2, 1.1, 0.66, -0.24),
]
const TRAWLER_DECK_Y: float = 0.12
## The deckhouse (front, back, half width, roof height).
const HOUSE_FRONT: float = -2.45
const HOUSE_BACK: float = -1.05
const HOUSE_HALF_WIDTH: float = 0.72
const HOUSE_ROOF: float = 1.36
const TRAWLER_MAST_Z: float = -1.3
const TRAWLER_MAST_HEIGHT: float = 3.0
const TRAWLER_BOOM_HEIGHT: float = 2.0
const TRAWLER_BOOM_LENGTH: float = 2.0
const TRAWLER_PENNANT_HEIGHT: float = 4.36
const TRAWLER_RUDDER_Z: float = 3.27
## The raised helm platform at the stern (you stand on it).
const HELM_TOP: float = 0.42
## Where the Claw Crane's plate is (keep in step with trawler.tres).
const TRAWLER_CRANE_MOUNT := Vector3(0.8, 0.12, 1.15)


static func _trawler() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_hull(kit, TRAWLER_STATIONS, _trawler_paint, TRAWLER_YELLOW)
	_interior(kit, TRAWLER_STATIONS, TRAWLER_DECK_Y, 10, TRAWLER_INNER, DECK_A, DECK_B)
	kit.box(Vector3(0.0, 0.78, -3.6), Vector3(0.1, 0.9, 0.1), TRAWLER_YELLOW,
			Basis(Vector3.RIGHT, deg_to_rad(-10.0)))
	_trawler_railing(kit)
	_deckhouse(kit)
	_mast(kit, TRAWLER_MAST_Z, HOUSE_ROOF + 0.035, TRAWLER_MAST_HEIGHT, 0.07, TRAWLER_BOOM_HEIGHT)
	_trawler_props(kit)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, TRAWLER_MAST_Z)
	var sail := func(s: float, t: float) -> Color:
		if s > 0.2 and s < 0.42 and t > 0.3 and t < 0.48:
			return TANBARK_PATCH
		if absf(t - 0.62) < 0.035:
			return TRAWLER_CREAM
		return TANBARK
	parts.boom = _boom_and_sail(TRAWLER_BOOM_HEIGHT, TRAWLER_BOOM_LENGTH, 4.28, 0.05, sail)
	parts.pennant_pivot = Vector3(0.0, TRAWLER_PENNANT_HEIGHT, TRAWLER_MAST_Z)
	parts.pennant = _pennant(0.9, 0.12, TRAWLER_GREEN, TRAWLER_YELLOW)
	parts.rudder_pivot = Vector3(0.0, 0.0, TRAWLER_RUDDER_Z)
	parts.tiller_handle = Vector3(0.0, HELM_TOP + 0.6, -0.86)
	parts.rudder = _rudder(Vector3(0.07, 0.9, 0.42), -0.05, HELM_TOP + 0.6, 0.9)
	return parts


static func _trawler_paint(_station: int, segment: int) -> Color:
	match segment:
		0, 5:
			return TRAWLER_GREEN
		1, 4:
			return TRAWLER_CREAM
	return HULL_BOTTOM


## A yellow pipe railing along both sides, from the bow shoulders to the stern.
static func _trawler_railing(kit: MeshKit) -> void:
	var posts: int = 11
	var z0: float = -2.7
	var z1: float = 3.1
	for sx: float in [-1.0, 1.0]:
		var prev_top := Vector3.ZERO
		var prev_mid := Vector3.ZERO
		for i: int in posts:
			var z: float = lerpf(z0, z1, float(i) / float(posts - 1))
			var x: float = sx * (_half_width_at(TRAWLER_STATIONS, z) - WALL * 0.5)
			var y: float = _gunwale_at(TRAWLER_STATIONS, z) + RIM_H
			var top := Vector3(x, y + 0.38, z)
			var mid := Vector3(x, y + 0.19, z)
			kit.bar(Vector3(x, y, z), top, 0.03, TRAWLER_YELLOW)
			if i > 0:
				kit.bar(prev_top, top, 0.035, TRAWLER_YELLOW)
				kit.bar(prev_mid, mid, 0.025, TRAWLER_YELLOW)
			prev_top = top
			prev_mid = mid


static func _deckhouse(kit: MeshKit) -> void:
	var deck: float = TRAWLER_DECK_Y
	var h: float = HOUSE_ROOF - deck
	var zc: float = (HOUSE_FRONT + HOUSE_BACK) * 0.5
	var length: float = HOUSE_BACK - HOUSE_FRONT
	var w: float = HOUSE_HALF_WIDTH
	kit.box(Vector3(0.0, deck + h * 0.5, zc), Vector3(w * 2.0, h, length), HOUSE_WHITE)
	# Green skirt along the bottom.
	kit.box(Vector3(0.0, deck + 0.1, zc), Vector3(w * 2.0 + 0.02, 0.2, length + 0.02), TRAWLER_GREEN)
	# Roof with an overhang.
	kit.box(Vector3(0.0, HOUSE_ROOF + 0.02, zc), Vector3(w * 2.0 + 0.18, 0.06, length + 0.22), ROOF_RED)
	# Windows: three across the front, two down each side, one in the back.
	var wy: float = HOUSE_ROOF - 0.33
	for i: int in 3:
		var x: float = (float(i) - 1.0) * 0.44
		kit.box(Vector3(x, wy, HOUSE_FRONT - 0.005), Vector3(0.36, 0.32, 0.02), GLASS)
	for sx: float in [-1.0, 1.0]:
		for zz: float in [-2.12, -1.6]:
			kit.box(Vector3(sx * (w + 0.005), wy, zz), Vector3(0.02, 0.3, 0.36), GLASS)
		_life_ring(kit, Vector3(sx * (w + 0.03), deck + 0.6, zc + 0.05), Vector3(sx, 0.0, 0.0), 0.16)
	kit.box(Vector3(-0.38, wy, HOUSE_BACK + 0.005), Vector3(0.36, 0.3, 0.02), GLASS)
	# Back door with a porthole and a brass knob.
	kit.box(Vector3(0.25, deck + 0.52, HOUSE_BACK + 0.008), Vector3(0.44, 0.96, 0.03), DECK_B)
	_porthole(kit, Vector3(0.25, deck + 0.78, HOUSE_BACK + 0.024), Vector3.BACK, 0.09)
	kit.shininess = 0.8
	kit.box(Vector3(0.08, deck + 0.5, HOUSE_BACK + 0.03), Vector3(0.05, 0.05, 0.03), KNOB)
	# Funnel with a red band (black inside), a brass horn and a searchlight.
	var funnel := Vector3(0.34, HOUSE_ROOF + 0.05, -2.05)
	kit.shininess = 0.3
	kit.frustum(funnel, Vector3.UP, 0.52, 0.15, 0.13, 10, TRAWLER_YELLOW)
	kit.shininess = 0.0
	kit.torus(funnel + Vector3(0.0, 0.4, 0.0), Vector3.UP, 0.138, 0.03, 10, 3, ROOF_RED)
	kit.disc(funnel + Vector3(0.0, 0.525, 0.0), Vector3.UP, 0.125, 10, FUNNEL_BLACK)
	kit.shininess = 0.85
	kit.frustum(Vector3(-0.42, HOUSE_ROOF + 0.17, -2.0), Vector3.FORWARD, 0.32, 0.035, 0.1, 8, KNOB)
	kit.frustum(Vector3(-0.3, HOUSE_ROOF + 0.05, -1.55), Vector3.UP, 0.1, 0.03, 0.03, 6, KNOB)
	kit.shininess = 0.0
	kit.frustum(Vector3(-0.3, HOUSE_ROOF + 0.2, -1.47), Vector3.FORWARD, 0.18, 0.08, 0.09, 8, DRUM_STEEL)
	kit.disc(Vector3(-0.3, HOUSE_ROOF + 0.2, -1.65), Vector3.FORWARD, 0.088, 8, SAIL)


static func _trawler_props(kit: MeshKit) -> void:
	var deck: float = TRAWLER_DECK_Y
	# Fish hatch in the middle of the deck (the trash pile sits on it).
	kit.box(Vector3(0.1, deck + 0.03, -0.15), Vector3(1.2, 0.06, 1.0), WOOD_DARK)
	kit.box(Vector3(0.1, deck + 0.065, -0.15), Vector3(1.06, 0.02, 0.86), HATCH)
	# Raised helm platform at the stern, with a step.
	kit.box(Vector3(-0.3, (deck + HELM_TOP) * 0.5, 2.6), Vector3(1.3, HELM_TOP - deck, 0.95), DECK_B)
	kit.box(Vector3(-0.3, HELM_TOP - 0.01, 2.6), Vector3(1.34, 0.03, 0.99), DECK_A)
	kit.box(Vector3(-0.3, deck + 0.08, 2.03), Vector3(0.6, 0.16, 0.2), DECK_B)
	# Anchor winch on the foredeck.
	var fwd := Vector3(0.0, deck + 0.17, -2.9)
	kit.frustum(fwd + Vector3(-0.22, 0.0, 0.0), Vector3.RIGHT, 0.44, 0.1, 0.1, 8, DRUM_STEEL)
	for sx: float in [-1.0, 1.0]:
		kit.disc(fwd + Vector3(sx * 0.225, 0.0, 0.0), Vector3(sx, 0.0, 0.0), 0.15, 8, PLATE_BOLT)
	# Trawl winch drum at the stern (starboard), wound with cable.
	var drum := Vector3(0.65, deck + 0.24, 2.45)
	kit.frustum(drum + Vector3(-0.2, 0.0, 0.0), Vector3.RIGHT, 0.4, 0.15, 0.15, 10, FUNNEL_BLACK)
	for sx: float in [-1.0, 1.0]:
		kit.disc(drum + Vector3(sx * 0.205, 0.0, 0.0), Vector3(sx, 0.0, 0.0), 0.22, 10, TRAWLER_GREEN)
	kit.box(drum + Vector3(0.0, -0.13, 0.0), Vector3(0.5, 0.22, 0.18), TRAWLER_GREEN)
	# A stack of fish crates on the port side.
	_crate(kit, Vector3(-0.8, deck + 0.11, 0.55), Vector3(0.42, 0.22, 0.32), BUOY_ORANGE, 6.0)
	_crate(kit, Vector3(-0.8, deck + 0.33, 0.56), Vector3(0.42, 0.22, 0.32), SKIFF_BLUE, -4.0)
	_crate(kit, Vector3(-0.74, deck + 0.11, 0.98), Vector3(0.42, 0.22, 0.32), SKIFF_BLUE, -9.0)
	# Coiled rope and the Claw Crane's plate.
	kit.torus(Vector3(-0.95, deck + 0.04, 1.75), Vector3.UP, 0.17, 0.04, 10, 5, ROPE)
	kit.torus(Vector3(-0.95, deck + 0.11, 1.75), Vector3.UP, 0.14, 0.036, 10, 5, ROPE)
	_crane_plate(kit, TRAWLER_CRANE_MOUNT)
	# Fenders over both sides.
	for z: float in [-1.6, 0.4, 2.2]:
		_fender(kit, TRAWLER_STATIONS, z, 1.0, 0.32)
		_fender(kit, TRAWLER_STATIONS, z + 0.5, -1.0, 0.32)


# =============================================================================
# Phase 5 shared bits
# =============================================================================

## A round drone landing pad: a painted disc with a big letter-free "+" and
## little lights round the rim.
static func _drone_pad(kit: MeshKit, at: Vector3, radius: float) -> void:
	kit.disc(at + Vector3(0.0, 0.008, 0.0), Vector3.UP, radius, 16, PAD_GREY)
	kit.torus(at + Vector3(0.0, 0.012, 0.0), Vector3.UP, radius * 0.92, 0.025, 16, 3, PAD_YELLOW)
	kit.box(at + Vector3(0.0, 0.014, 0.0), Vector3(radius * 0.9, 0.006, radius * 0.22), PAD_YELLOW)
	kit.box(at + Vector3(0.0, 0.014, 0.0), Vector3(radius * 0.22, 0.006, radius * 0.9), PAD_YELLOW)
	kit.shininess = 0.8
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0
		kit.ellipsoid(at + Vector3(cos(a), 0.0, sin(a)) * radius + Vector3(0.0, 0.025, 0.0),
				Vector3(0.035, 0.03, 0.035), 3, 6, PAD_LIGHT)
	kit.shininess = 0.0


## A boom mount: a chunky bollard with a winch on the deck edge.
static func _boom_mount(kit: MeshKit, stations: Array[Vector4], z: float, side: float) -> void:
	var hw: float = _half_width_at(stations, z)
	var top: float = _gunwale_at(stations, z) + RIM_H
	var at := Vector3(side * (hw - 0.05), top, z)
	kit.frustum(at, Vector3.UP, 0.14, 0.11, 0.09, 8, DRUM_STEEL)
	kit.frustum(at + Vector3(side * 0.05, 0.08, 0.0), Vector3(side, 0.0, 0.0), 0.22, 0.05, 0.05, 8, PLATE_BOLT)
	kit.torus(at + Vector3(side * 0.24, 0.08, 0.0), Vector3(side, 0.0, 0.0), 0.06, 0.018, 8, 3, BUOY_ORANGE)


## A railing along both sides from z0 to z1 (posts + top rail + middle rail).
static func _railing(kit: MeshKit, stations: Array[Vector4], z0: float, z1: float, posts: int,
		height: float, color: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		var prev_top := Vector3.ZERO
		var prev_mid := Vector3.ZERO
		for i: int in posts:
			var z: float = lerpf(z0, z1, float(i) / float(posts - 1))
			var x: float = sx * (_half_width_at(stations, z) - WALL * 0.5)
			var y: float = _gunwale_at(stations, z) + RIM_H
			var top := Vector3(x, y + height, z)
			var mid := Vector3(x, y + height * 0.5, z)
			kit.bar(Vector3(x, y, z), top, 0.03, color)
			if i > 0:
				kit.bar(prev_top, top, 0.035, color)
				kit.bar(prev_mid, mid, 0.025, color)
			prev_top = top
			prev_mid = mid


## A raised flat platform (helm deck, quarterdeck, bridge) filling the hull
## between z0 and z1 at height `top`, with a plank top and a front wall.
static func _platform(kit: MeshKit, stations: Array[Vector4], deck_y: float, z0: float, z1: float,
		top: float, wall: Color, deck_a: Color, deck_b: Color) -> void:
	var steps: int = 6
	for i: int in steps:
		var za: float = lerpf(z0, z1, float(i) / float(steps))
		var zb: float = lerpf(z0, z1, float(i + 1) / float(steps))
		var wa: float = _half_width_at(stations, za) * 0.93 - WALL
		var wb: float = _half_width_at(stations, zb) * 0.93 - WALL
		var strips: int = 8
		for k: int in strips:
			var f0: float = float(k) / float(strips)
			var f1: float = float(k + 1) / float(strips)
			kit.quad(Vector3(lerpf(-wa, wa, f0), top, za), Vector3(lerpf(-wa, wa, f1), top, za),
					Vector3(lerpf(-wb, wb, f1), top, zb), Vector3(lerpf(-wb, wb, f0), top, zb),
					deck_a if k % 2 == 0 else deck_b, Vector3.UP)
	var w0: float = _half_width_at(stations, z0) * 0.93 - WALL
	kit.quad(Vector3(-w0, top, z0), Vector3(w0, top, z0), Vector3(w0, deck_y, z0), Vector3(-w0, deck_y, z0),
			wall, Vector3.FORWARD)
	kit.box(Vector3(0.0, top + 0.02, z0), Vector3(w0 * 2.0, 0.04, 0.08), WOOD_DARK)


# =============================================================================
# Tier 4: the Cleanup Barge. A wide, flat working barge: hazard stripes,
# steel deck plates, a pilothouse up front with a spinning radar, drone pads.
# =============================================================================
const BARGE_TEAL := Color("2a7d8c")
const BARGE_TEAL_DARK := Color("1d5a66")
const HAZARD := Color("ffcf3f")
const HAZARD_INK := Color("2b2a33")
const STEEL_DECK_A := Color("9fb0bd")
const STEEL_DECK_B := Color("8a9caa")
const PAD_GREY := Color("5b6874")
const PAD_YELLOW := Color("ffd23f")
const PAD_LIGHT := Color("7dff6a")
const BARGE_SAIL := Color("f4f1e6")
const BARGE_SAIL_BAND := Color("2fb5a8")

const BARGE_STATIONS: Array[Vector4] = [
	Vector4(-4.6, 1.45, 0.98, 0.35),
	Vector4(-4.25, 1.82, 0.86, -0.12),
	Vector4(-3.4, 2.0, 0.78, -0.4),
	Vector4(-1.6, 2.05, 0.72, -0.5),
	Vector4(1.2, 2.05, 0.72, -0.5),
	Vector4(3.3, 2.0, 0.74, -0.44),
	Vector4(4.45, 1.86, 0.8, -0.3),
]
const BARGE_DECK_Y: float = 0.16
const BARGE_HOUSE_FRONT: float = -3.2
const BARGE_HOUSE_BACK: float = -1.75
const BARGE_HOUSE_HALF_WIDTH: float = 0.95
const BARGE_HOUSE_ROOF: float = 1.95
const BARGE_MAST_Z: float = -0.7
const BARGE_BOOM_HEIGHT: float = 2.3
const BARGE_BOOM_LENGTH: float = 2.3
const BARGE_PENNANT_HEIGHT: float = 4.6
const BARGE_HELM_TOP: float = 0.62
const BARGE_HELM_FRONT: float = 3.2
const BARGE_RUDDER_Z: float = 4.5
## Keep in step with data/boats/cleanup_barge.tres.
const BARGE_CRANE_MOUNT := Vector3(1.3, 0.16, 1.0)
const BARGE_PADS: Array[Vector3] = [
	Vector3(0.0, 1.985, -2.47), Vector3(-1.3, 0.16, -0.7), Vector3(1.3, 0.16, -0.7),
]


static func _cleanup_barge() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_hull(kit, BARGE_STATIONS, _barge_paint, HAZARD)
	_interior(kit, BARGE_STATIONS, BARGE_DECK_Y, 12, BARGE_TEAL_DARK, STEEL_DECK_A, STEEL_DECK_B)
	_railing(kit, BARGE_STATIONS, -3.9, 4.2, 13, 0.36, HAZARD)
	_barge_house(kit)
	_mast(kit, BARGE_MAST_Z, BARGE_DECK_Y, 4.4, 0.08, BARGE_BOOM_HEIGHT)
	_barge_props(kit)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, BARGE_MAST_Z)
	var sail := func(_s: float, t: float) -> Color:
		if absf(t - 0.35) < 0.05 or absf(t - 0.7) < 0.05:
			return BARGE_SAIL_BAND
		return BARGE_SAIL
	parts.boom = _boom_and_sail(BARGE_BOOM_HEIGHT, BARGE_BOOM_LENGTH, 4.45, 0.055, sail)
	parts.pennant_pivot = Vector3(0.0, BARGE_PENNANT_HEIGHT, BARGE_MAST_Z)
	parts.pennant = _pennant(1.0, 0.14, HAZARD, BARGE_TEAL)
	parts.rudder_pivot = Vector3(0.0, 0.0, BARGE_RUDDER_Z)
	parts.tiller_handle = Vector3(0.0, BARGE_HELM_TOP + 0.6, -0.86)
	parts.rudder = _rudder(Vector3(0.08, 1.0, 0.5), -0.1, BARGE_HELM_TOP + 0.6, 0.9)
	parts.add_spinner(_radar(), Vector3(0.55, BARGE_HOUSE_ROOF + 0.05, -2.05), Vector3.UP, 0.4)
	return parts


static func _barge_paint(_station: int, segment: int) -> Color:
	match segment:
		0, 5:
			return BARGE_TEAL
		1, 4:
			return HAZARD
	return HULL_BOTTOM


static func _barge_house(kit: MeshKit) -> void:
	var deck: float = BARGE_DECK_Y
	var h: float = BARGE_HOUSE_ROOF - deck
	var zc: float = (BARGE_HOUSE_FRONT + BARGE_HOUSE_BACK) * 0.5
	var length: float = BARGE_HOUSE_BACK - BARGE_HOUSE_FRONT
	var w: float = BARGE_HOUSE_HALF_WIDTH
	kit.box(Vector3(0.0, deck + h * 0.5, zc), Vector3(w * 2.0, h, length), HOUSE_WHITE)
	# Hazard skirt, roof with a lip, and wrap-around windows.
	kit.box(Vector3(0.0, deck + 0.12, zc), Vector3(w * 2.0 + 0.02, 0.24, length + 0.02), HAZARD)
	for i: int in 6:
		kit.box(Vector3(-w + 0.18 + float(i) * 0.33, deck + 0.12, BARGE_HOUSE_FRONT - 0.012),
				Vector3(0.1, 0.26, 0.004), HAZARD_INK, Basis(Vector3.BACK, 0.6))
	kit.box(Vector3(0.0, BARGE_HOUSE_ROOF + 0.03, zc), Vector3(w * 2.0 + 0.2, 0.06, length + 0.2), BARGE_TEAL)
	var wy: float = BARGE_HOUSE_ROOF - 0.42
	for i: int in 3:
		kit.box(Vector3((float(i) - 1.0) * 0.6, wy, BARGE_HOUSE_FRONT - 0.005), Vector3(0.5, 0.42, 0.02), GLASS)
	for sx: float in [-1.0, 1.0]:
		kit.box(Vector3(sx * (w + 0.005), wy, zc), Vector3(0.02, 0.4, 1.0), GLASS)
		_life_ring(kit, Vector3(sx * (w + 0.03), deck + 0.75, zc + 0.45), Vector3(sx, 0.0, 0.0), 0.18)
	# Back door and a ladder up to the roof pad.
	kit.box(Vector3(-0.35, deck + 0.55, BARGE_HOUSE_BACK + 0.008), Vector3(0.5, 1.0, 0.03), BARGE_TEAL_DARK)
	_porthole(kit, Vector3(-0.35, deck + 0.82, BARGE_HOUSE_BACK + 0.026), Vector3.BACK, 0.1)
	for k: int in 6:
		kit.box(Vector3(0.45, deck + 0.2 + float(k) * 0.3, BARGE_HOUSE_BACK + 0.06), Vector3(0.36, 0.03, 0.03), DRUM_STEEL)
	for sx: float in [0.27, 0.63]:
		kit.box(Vector3(sx, (deck + BARGE_HOUSE_ROOF) * 0.5 + 0.1, BARGE_HOUSE_BACK + 0.06),
				Vector3(0.03, h + 0.2, 0.03), DRUM_STEEL)
	# The drone pad on the roof, a horn and a searchlight.
	_drone_pad(kit, BARGE_PADS[0], 0.62)
	kit.shininess = 0.85
	kit.frustum(Vector3(-0.7, BARGE_HOUSE_ROOF + 0.16, -2.9), Vector3.FORWARD, 0.3, 0.035, 0.1, 8, KNOB)
	kit.shininess = 0.0


## A little radar bar on a post (spins on the pilothouse roof).
static func _radar() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3.ZERO, Vector3.UP, 0.25, 0.04, 0.03, 6, DRUM_STEEL)
	kit.box(Vector3(0.0, 0.3, 0.0), Vector3(0.7, 0.1, 0.09), HOUSE_WHITE)
	kit.box(Vector3(0.0, 0.3, -0.05), Vector3(0.66, 0.06, 0.01), BARGE_TEAL)
	kit.ellipsoid(Vector3(0.0, 0.3, 0.0), Vector3(0.06, 0.06, 0.06), 3, 6, HAZARD)
	return kit.commit()


static func _barge_props(kit: MeshKit) -> void:
	var deck: float = BARGE_DECK_Y
	# Deck pads beside the mast.
	_drone_pad(kit, BARGE_PADS[1], 0.55)
	_drone_pad(kit, BARGE_PADS[2], 0.55)
	# The trash hatch (the deck pile sits on it), the Recycler's plinth.
	kit.box(Vector3(-0.6, deck + 0.03, 1.4), Vector3(1.4, 0.06, 1.2), HAZARD_INK)
	kit.box(Vector3(-0.6, deck + 0.065, 1.4), Vector3(1.26, 0.02, 1.06), HATCH)
	kit.box(Vector3(0.55, deck + 0.1, 2.85), Vector3(1.0, 0.2, 1.0), DRUM_STEEL)
	kit.box(Vector3(0.55, deck + 0.205, 2.85), Vector3(1.04, 0.02, 1.04), HAZARD)
	# Raised helm deck at the stern, with a step.
	_platform(kit, BARGE_STATIONS, deck, BARGE_HELM_FRONT, 4.35, BARGE_HELM_TOP, BARGE_TEAL_DARK, DECK_A, DECK_B)
	kit.box(Vector3(-0.6, deck + 0.12, BARGE_HELM_FRONT - 0.16), Vector3(0.7, 0.24, 0.3), DECK_B)
	# Bollards at the corners, a coil of hose, oil drums, the crane's plate.
	for p: Vector3 in [Vector3(-1.6, deck, -3.6), Vector3(1.6, deck, -3.6), Vector3(-1.65, deck, 3.0)]:
		kit.frustum(p, Vector3.UP, 0.22, 0.1, 0.08, 8, HAZARD_INK)
		kit.frustum(p + Vector3(0.0, 0.22, 0.0), Vector3.UP, 0.05, 0.12, 0.12, 8, HAZARD_INK)
	kit.torus(Vector3(-1.3, deck + 0.04, 2.2), Vector3.UP, 0.22, 0.05, 12, 5, BUOY_ORANGE)
	kit.torus(Vector3(-1.3, deck + 0.13, 2.2), Vector3.UP, 0.18, 0.045, 12, 5, BUOY_ORANGE)
	for p2: Vector3 in [Vector3(1.55, deck, 2.1), Vector3(1.55, deck, 1.7)]:
		kit.frustum(p2, Vector3.UP, 0.5, 0.16, 0.16, 10, BARGE_TEAL)
		kit.torus(p2 + Vector3(0.0, 0.17, 0.0), Vector3.UP, 0.165, 0.02, 10, 3, HAZARD)
		kit.disc(p2 + Vector3(0.0, 0.501, 0.0), Vector3.UP, 0.15, 10, DRUM_STEEL)
	_crane_plate(kit, BARGE_CRANE_MOUNT)
	for z: float in [-2.4, 0.2, 2.6]:
		_fender(kit, BARGE_STATIONS, z, 1.0, 0.36)
		_fender(kit, BARGE_STATIONS, z + 0.6, -1.0, 0.36)


# =============================================================================
# Tier 5: the Eco Galleon. A proud old-style sailing ship, kelp green and
# gold: square sails with a leaf on them, a quarterdeck at the stern where
# you steer, and a cheerful sea turtle as its figurehead.
# =============================================================================
const GALLEON_GREEN := Color("2e6b4f")
const GALLEON_GREEN_DARK := Color("1f4a37")
const GALLEON_GOLD := Color("f1c84c")
const GALLEON_CREAM := Color("f7ead0")
const GALLEON_SAIL := Color("fbf1dc")
const GALLEON_SAIL_SHADE := Color("efe0c2")
const LEAF_GREEN := Color("5cbf5a")
const TURTLE_SHELL := Color("5a9a52")
const TURTLE_SKIN := Color("9ed37a")
const TURTLE_SPOT := Color("3e7a3a")

const GALLEON_STATIONS: Array[Vector4] = [
	Vector4(-6.2, 0.1, 1.9, 0.9),
	Vector4(-5.6, 1.0, 1.55, 0.0),
	Vector4(-4.6, 1.7, 1.3, -0.5),
	Vector4(-2.6, 2.05, 1.15, -0.75),
	Vector4(0.0, 2.1, 1.1, -0.8),
	Vector4(2.6, 2.05, 1.2, -0.72),
	Vector4(4.6, 1.85, 1.5, -0.5),
	Vector4(5.9, 1.55, 1.9, -0.2),
]
const GALLEON_DECK_Y: float = 0.3
const GALLEON_QUARTER_FRONT: float = 3.45
const GALLEON_QUARTER_TOP: float = 1.25
const GALLEON_FORE_BACK: float = -4.1
const GALLEON_FORE_TOP: float = 0.95
const GALLEON_FOREMAST_Z: float = -3.4
const GALLEON_MAINMAST_Z: float = -0.6
const GALLEON_MIZZEN_Z: float = 5.5
const GALLEON_BOOM_HEIGHT: float = 3.4
const GALLEON_BOOM_LENGTH: float = 3.0
const GALLEON_PENNANT_HEIGHT: float = 8.0
const GALLEON_RUDDER_Z: float = 5.95
## Keep in step with data/boats/eco_galleon.tres.
const GALLEON_CRANE_MOUNT := Vector3(1.25, 1.25, 5.25)
const GALLEON_BOOM_MOUNT_Z: float = -4.4
const GALLEON_PADS: Array[Vector3] = [
	Vector3(0.0, 0.95, -4.85), Vector3(-1.2, 0.3, -1.9), Vector3(1.2, 0.3, -1.9),
]


static func _eco_galleon() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_hull(kit, GALLEON_STATIONS, _galleon_paint, GALLEON_GOLD)
	_interior(kit, GALLEON_STATIONS, GALLEON_DECK_Y, 12, GALLEON_GREEN_DARK, DECK_A, DECK_B)
	_galleon_decks(kit)
	_mast(kit, GALLEON_FOREMAST_Z, GALLEON_DECK_Y, 6.4, 0.11, 2.0)
	_mast(kit, GALLEON_MAINMAST_Z, GALLEON_DECK_Y, 7.6, 0.13, GALLEON_BOOM_HEIGHT)
	_mast(kit, GALLEON_MIZZEN_Z, GALLEON_QUARTER_TOP, 4.6, 0.09, 3.2)
	_square_sail(kit, GALLEON_FOREMAST_Z, 2.0, 4.1, 1.7, 1.45, true)
	_square_sail(kit, GALLEON_FOREMAST_Z, 4.5, 6.2, 1.3, 1.1, false)
	_square_sail(kit, GALLEON_MAINMAST_Z, 5.6, 7.4, 1.35, 1.15, false)
	_square_sail(kit, GALLEON_MIZZEN_Z, GALLEON_QUARTER_TOP + 2.5, GALLEON_QUARTER_TOP + 4.3, 1.1, 0.95, false)
	_turtle_figurehead(kit)
	_galleon_props(kit)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, GALLEON_MAINMAST_Z)
	var sail := func(s: float, t: float) -> Color:
		if Vector2(s - 0.45, t - 0.45).length() < 0.11:
			return LEAF_GREEN
		if absf(s - 0.3) < 0.02 or absf(s - 0.65) < 0.02:
			return GALLEON_SAIL_SHADE
		return GALLEON_SAIL
	parts.boom = _boom_and_sail(GALLEON_BOOM_HEIGHT, GALLEON_BOOM_LENGTH, 5.3, 0.07, sail)
	parts.pennant_pivot = Vector3(0.0, GALLEON_PENNANT_HEIGHT, GALLEON_MAINMAST_Z)
	parts.pennant = _pennant(1.6, 0.18, LEAF_GREEN, GALLEON_GOLD)
	parts.rudder_pivot = Vector3(0.0, 0.0, GALLEON_RUDDER_Z)
	parts.tiller_handle = Vector3(0.0, GALLEON_QUARTER_TOP + 0.6, -1.1)
	parts.rudder = _rudder(Vector3(0.1, 1.6, 0.7), -0.1, GALLEON_QUARTER_TOP + 0.6, 1.1)
	return parts


static func _galleon_paint(station: int, segment: int) -> Color:
	match segment:
		0, 5:
			return GALLEON_GREEN if station != 6 else GALLEON_GOLD
		1, 4:
			return GALLEON_CREAM
	return HULL_BOTTOM


## A square sail hanging from a yard (cross spar) on a mast: billows forward
## in the wind. `wide`/`narrow` = half widths at the bottom/top; `leaf` paints
## the big green leaf on it.
static func _square_sail(kit: MeshKit, mast_z: float, bottom_y: float, top_y: float, wide: float,
		narrow: float, leaf: bool) -> void:
	kit.bar(Vector3(-narrow - 0.15, top_y + 0.05, mast_z - 0.12), Vector3(narrow + 0.15, top_y + 0.05, mast_z - 0.12),
			0.07, WOOD_DARK)
	kit.bar(Vector3(-wide - 0.1, bottom_y - 0.02, mast_z - 0.12), Vector3(wide + 0.1, bottom_y - 0.02, mast_z - 0.12),
			0.055, WOOD_DARK)
	var point := func(s: float, t: float) -> Vector3:
		var half: float = lerpf(wide, narrow, t)
		return Vector3(lerpf(-half, half, s), lerpf(bottom_y, top_y, t), mast_z - 0.16)
	var paint := func(s: float, t: float) -> Color:
		if leaf and Vector2((s - 0.5) * 1.6, t - 0.5).length() < 0.2:
			return LEAF_GREEN if absf(s - 0.5) > 0.02 else GALLEON_GREEN_DARK
		if absf(t - 0.5) < 0.04:
			return GALLEON_SAIL_SHADE
		return GALLEON_SAIL
	var flex := func(s: float, t: float) -> Vector2:
		return Vector2(sin(PI * s) * sin(PI * t) * 1.2, 0.0)
	kit.cloth(point, paint, flex, 10, 8, Vector3.FORWARD)


static func _galleon_decks(kit: MeshKit) -> void:
	var deck: float = GALLEON_DECK_Y
	# Quarterdeck (stern): you steer from up here.
	_platform(kit, GALLEON_STATIONS, deck, GALLEON_QUARTER_FRONT, 5.85, GALLEON_QUARTER_TOP,
			GALLEON_GREEN_DARK, DECK_A, DECK_B)
	# Forecastle (bow): a raised deck with the forward drone pad.
	var steps: int = 4
	for i: int in steps:
		var za: float = lerpf(-5.5, GALLEON_FORE_BACK, float(i) / float(steps))
		var zb: float = lerpf(-5.5, GALLEON_FORE_BACK, float(i + 1) / float(steps))
		var wa: float = _half_width_at(GALLEON_STATIONS, za) * 0.93 - WALL
		var wb: float = _half_width_at(GALLEON_STATIONS, zb) * 0.93 - WALL
		kit.quad(Vector3(-wa, GALLEON_FORE_TOP, za), Vector3(wa, GALLEON_FORE_TOP, za),
				Vector3(wb, GALLEON_FORE_TOP, zb), Vector3(-wb, GALLEON_FORE_TOP, zb),
				DECK_A if i % 2 == 0 else DECK_B, Vector3.UP)
	var wf: float = _half_width_at(GALLEON_STATIONS, GALLEON_FORE_BACK) * 0.93 - WALL
	kit.quad(Vector3(wf, GALLEON_FORE_TOP, GALLEON_FORE_BACK), Vector3(-wf, GALLEON_FORE_TOP, GALLEON_FORE_BACK),
			Vector3(-wf, deck, GALLEON_FORE_BACK), Vector3(wf, deck, GALLEON_FORE_BACK), GALLEON_GREEN_DARK, Vector3.BACK)
	# Gold rails on the quarterdeck front and stairs up to it.
	var wq: float = _half_width_at(GALLEON_STATIONS, GALLEON_QUARTER_FRONT) * 0.93 - WALL
	for k: int in 9:
		var x: float = lerpf(-wq + 0.1, wq - 0.1, float(k) / 8.0)
		if absf(x) < 0.45:
			continue
		kit.frustum(Vector3(x, GALLEON_QUARTER_TOP, GALLEON_QUARTER_FRONT + 0.05), Vector3.UP, 0.42, 0.035, 0.03, 6, GALLEON_GOLD)
	for sx: float in [-1.0, 1.0]:
		kit.bar(Vector3(sx * (wq - 0.1), GALLEON_QUARTER_TOP + 0.44, GALLEON_QUARTER_FRONT + 0.05),
				Vector3(sx * 0.45, GALLEON_QUARTER_TOP + 0.44, GALLEON_QUARTER_FRONT + 0.05), 0.05, GALLEON_GOLD)
	for k2: int in 4:
		var y: float = lerpf(deck, GALLEON_QUARTER_TOP, float(k2 + 1) / 5.0)
		kit.box(Vector3(0.0, y - 0.04, GALLEON_QUARTER_FRONT - 0.85 + float(k2) * 0.2), Vector3(0.85, 0.08, 0.22), DECK_B)
	# Stern windows and a gold lantern.
	for sx2: float in [-0.9, -0.3, 0.3, 0.9]:
		kit.box(Vector3(sx2, 1.45, 5.92), Vector3(0.36, 0.42, 0.02), GLASS)
		kit.box(Vector3(sx2, 1.45, 5.93), Vector3(0.4, 0.04, 0.02), GALLEON_GOLD)
	kit.shininess = 0.8
	kit.frustum(Vector3(0.0, 1.95, 5.75), Vector3.UP, 0.32, 0.12, 0.09, 8, GALLEON_GOLD)
	kit.ellipsoid(Vector3(0.0, 2.33, 5.75), Vector3(0.07, 0.07, 0.07), 3, 6, GALLEON_GOLD)
	kit.shininess = 0.0


## The figurehead: a big friendly sea turtle swimming out from the bow.
static func _turtle_figurehead(kit: MeshKit) -> void:
	var base := Vector3(0.0, 1.55, -6.25)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-25.0))
	kit.ellipsoid(base, Vector3(0.42, 0.22, 0.55), 5, 10, TURTLE_SHELL, tilt)
	kit.ellipsoid(base + tilt * Vector3(0.0, 0.12, 0.0), Vector3(0.3, 0.14, 0.4), 4, 8, TURTLE_SPOT, tilt)
	# Head with big happy eyes.
	var head: Vector3 = base + tilt * Vector3(0.0, 0.02, -0.68)
	kit.ellipsoid(head, Vector3(0.17, 0.15, 0.2), 4, 8, TURTLE_SKIN)
	for sx: float in [-1.0, 1.0]:
		kit.ellipsoid(head + Vector3(sx * 0.1, 0.07, -0.1), Vector3(0.055, 0.065, 0.04), 3, 6, Color.WHITE)
		kit.ellipsoid(head + Vector3(sx * 0.1, 0.075, -0.135), Vector3(0.028, 0.035, 0.02), 3, 6, HAZARD_INK)
		# Front flippers, spread wide like it's swimming.
		kit.ellipsoid(base + tilt * Vector3(sx * 0.48, -0.02, -0.25), Vector3(0.32, 0.05, 0.12), 3, 8, TURTLE_SKIN,
				Basis(Vector3.UP, sx * 0.5) * tilt)
	kit.box(head + Vector3(0.0, -0.05, -0.17), Vector3(0.1, 0.015, 0.02), HAZARD_INK)


static func _galleon_props(kit: MeshKit) -> void:
	var deck: float = GALLEON_DECK_Y
	_drone_pad(kit, GALLEON_PADS[0], 0.55)
	_drone_pad(kit, GALLEON_PADS[1], 0.55)
	_drone_pad(kit, GALLEON_PADS[2], 0.55)
	# The Recycler's plinth and the trash hatch on the quarterdeck.
	kit.box(Vector3(0.55, GALLEON_QUARTER_TOP + 0.005, 4.0), Vector3(1.0, 0.01, 1.0), GALLEON_GOLD)
	kit.box(Vector3(0.75, GALLEON_QUARTER_TOP + 0.02, 5.15), Vector3(0.95, 0.04, 0.8), HATCH)
	# Cannon-free gun ports: round portholes along both sides.
	for z: float in [-2.2, -0.8, 0.6, 2.0]:
		for sx: float in [-1.0, 1.0]:
			var hw: float = _half_width_at(GALLEON_STATIONS, z)
			_porthole(kit, Vector3(sx * (hw + 0.01), 0.75, z), Vector3(sx, 0.0, 0.0), 0.14)
	# Boom mounts at the bow shoulders.
	_boom_mount(kit, GALLEON_STATIONS, GALLEON_BOOM_MOUNT_Z, -1.0)
	_boom_mount(kit, GALLEON_STATIONS, GALLEON_BOOM_MOUNT_Z, 1.0)
	# Barrels, a ship's bell and rope coils on the main deck.
	for p: Vector3 in [Vector3(-1.45, deck, 1.6), Vector3(-1.45, deck, 2.15), Vector3(-1.0, deck, 2.0)]:
		kit.lathe(p, Vector3.UP, PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.25, 0.25), Vector2(0.2, 0.5)]), 10,
				PackedColorArray([DECK_B, DECK_B]))
		kit.torus(p + Vector3(0.0, 0.12, 0.0), Vector3.UP, 0.23, 0.018, 10, 3, WOOD_DARK)
		kit.torus(p + Vector3(0.0, 0.38, 0.0), Vector3.UP, 0.23, 0.018, 10, 3, WOOD_DARK)
	kit.torus(Vector3(1.3, deck + 0.04, 1.0), Vector3.UP, 0.2, 0.05, 12, 5, ROPE)
	kit.torus(Vector3(1.3, deck + 0.13, 1.0), Vector3.UP, 0.16, 0.045, 12, 5, ROPE)
	kit.shininess = 0.85
	kit.frustum(Vector3(0.0, deck + 1.7, GALLEON_MAINMAST_Z + 0.25), Vector3.DOWN, 0.28, 0.06, 0.15, 10, GALLEON_GOLD)
	kit.shininess = 0.0
	_crane_plate(kit, GALLEON_CRANE_MOUNT)
	_railing(kit, GALLEON_STATIONS, GALLEON_QUARTER_FRONT + 0.2, 5.8, 6, 0.4, GALLEON_GOLD)
	for z2: float in [-2.6, 0.4]:
		_fender(kit, GALLEON_STATIONS, z2, 1.0, 0.45)
		_fender(kit, GALLEON_STATIONS, z2 + 0.6, -1.0, 0.45)


# =============================================================================
# Tier 6: The Mothership. A gleaming eco-ship: a glass greenhouse dome full of
# trees in the middle, two wind turbines and a big uplink dish (for the
# Orbital Laser) on the bridge deck, tall wing sails, drone pads up front.
# =============================================================================
const MOTHER_WHITE := Color("f6f7f2")
const MOTHER_TEAL := Color("2fb5a8")
const MOTHER_TEAL_DARK := Color("1f7f78")
const MOTHER_GOLD := Color("f1c84c")
const DOME_FRAME := Color("e9eef2")
const DOME_GLASS := Color("9fe3e6")
const TREE_GREEN := Color("4cc46a")
const TREE_DARK := Color("2f8f4a")
const TRUNK := Color("8f5b35")
const WING_SAIL := Color("fbf7ee")
const WING_STRIPE := Color("2fb5a8")

const MOTHER_STATIONS: Array[Vector4] = [
	Vector4(-8.4, 0.1, 1.6, 0.8),
	Vector4(-7.6, 1.6, 1.35, -0.1),
	Vector4(-6.2, 2.7, 1.15, -0.6),
	Vector4(-3.5, 3.15, 1.0, -0.9),
	Vector4(0.0, 3.2, 0.95, -0.95),
	Vector4(3.5, 3.15, 1.0, -0.9),
	Vector4(6.4, 2.95, 1.1, -0.75),
	Vector4(8.1, 2.6, 1.2, -0.5),
]
const MOTHER_DECK_Y: float = 0.3
const MOTHER_BRIDGE_FRONT: float = 4.9
const MOTHER_BRIDGE_TOP: float = 1.6
const MOTHER_DOME_CENTER := Vector3(0.0, 0.3, -1.5)
const MOTHER_DOME_RADIUS: float = 2.3
const MOTHER_MAST_Z: float = 2.3
const MOTHER_BOOM_HEIGHT: float = 3.5
const MOTHER_BOOM_LENGTH: float = 2.1
const MOTHER_PENNANT_HEIGHT: float = 8.6
const MOTHER_RUDDER_Z: float = 8.1
## Keep in step with data/boats/mothership.tres.
const MOTHER_CRANE_MOUNT := Vector3(2.0, 1.6, 5.5)
const MOTHER_UPLINK := Vector3(0.0, 4.4, 7.4)
const MOTHER_BOOM_MOUNT_Z: float = -6.0
const MOTHER_PADS: Array[Vector3] = [
	Vector3(-1.2, 0.3, -4.6), Vector3(1.2, 0.3, -4.6), Vector3(-0.9, 0.3, -6.1), Vector3(0.9, 0.3, -6.1),
]
const MOTHER_TURBINES: Array[Vector3] = [Vector3(-2.35, 5.4, 7.5), Vector3(2.35, 5.4, 7.5)]


static func _mothership() -> Parts:
	var parts := Parts.new()
	var kit := MeshKit.new()
	_hull(kit, MOTHER_STATIONS, _mother_paint, MOTHER_GOLD)
	_interior(kit, MOTHER_STATIONS, MOTHER_DECK_Y, 14, MOTHER_TEAL_DARK, DECK_A, DECK_B)
	_railing(kit, MOTHER_STATIONS, -7.0, 7.9, 17, 0.4, MOTHER_WHITE)
	_greenhouse(kit)
	_mother_bridge(kit)
	_mast(kit, MOTHER_MAST_Z, MOTHER_DECK_Y, 8.2, 0.12, MOTHER_BOOM_HEIGHT)
	# A second, fixed wing sail on a short foremast (it billows too).
	_mast(kit, -5.2, MOTHER_DECK_Y, 5.0, 0.09, 1.6)
	_wing_sail(kit, -5.2, 1.7, 5.0, 1.6)
	for p: Vector3 in MOTHER_PADS:
		_drone_pad(kit, p, 0.55)
	_boom_mount(kit, MOTHER_STATIONS, MOTHER_BOOM_MOUNT_Z, -1.0)
	_boom_mount(kit, MOTHER_STATIONS, MOTHER_BOOM_MOUNT_Z, 1.0)
	for z: float in [-3.0, 0.0, 3.0]:
		_fender(kit, MOTHER_STATIONS, z, 1.0, 0.5)
		_fender(kit, MOTHER_STATIONS, z + 0.7, -1.0, 0.5)
	parts.hull = kit.commit()
	parts.boom_pivot = Vector3(0.0, 0.0, MOTHER_MAST_Z)
	var sail := func(_s: float, t: float) -> Color:
		if absf(t - 0.3) < 0.035 or absf(t - 0.62) < 0.035:
			return WING_STRIPE
		return WING_SAIL
	parts.boom = _boom_and_sail(MOTHER_BOOM_HEIGHT, MOTHER_BOOM_LENGTH, 8.0, 0.07, sail)
	parts.pennant_pivot = Vector3(0.0, MOTHER_PENNANT_HEIGHT, MOTHER_MAST_Z)
	parts.pennant = _pennant(1.8, 0.2, MOTHER_TEAL, MOTHER_GOLD)
	parts.rudder_pivot = Vector3(0.0, 0.0, MOTHER_RUDDER_Z)
	parts.tiller_handle = Vector3(0.0, MOTHER_BRIDGE_TOP + 0.6, -2.0)
	parts.rudder = _rudder(Vector3(0.12, 1.8, 0.9), -0.15, MOTHER_BRIDGE_TOP + 0.6, 2.0)
	for t: Vector3 in MOTHER_TURBINES:
		parts.add_spinner(_turbine_rotor(), t + Vector3(0.0, 0.0, -0.28), Vector3.BACK, 0.6)
	parts.add_spinner(_uplink_dish(), MOTHER_UPLINK, Vector3.UP, 0.05)
	return parts


static func _mother_paint(_station: int, segment: int) -> Color:
	match segment:
		0:
			return MOTHER_WHITE
		5:
			return MOTHER_WHITE
		1, 4:
			return MOTHER_TEAL
	return HULL_BOTTOM


## The greenhouse: a lattice dome (white ribs, a band of glass panes at the
## bottom) with round toon trees growing inside.
static func _greenhouse(kit: MeshKit) -> void:
	var c: Vector3 = MOTHER_DOME_CENTER
	var r: float = MOTHER_DOME_RADIUS
	kit.frustum(c, Vector3.UP, 0.35, r + 0.1, r + 0.05, 20, MOTHER_TEAL)
	var base: Vector3 = c + Vector3(0.0, 0.35, 0.0)
	# Soil and trees.
	kit.disc(base + Vector3(0.0, 0.02, 0.0), Vector3.UP, r - 0.05, 20, Color("6b4a2e"))
	var trees: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(1.1, 0.0, 0.6), Vector3(-1.0, 0.0, 0.8),
			Vector3(0.8, 0.0, -1.0), Vector3(-1.1, 0.0, -0.7), Vector3(0.2, 0.0, 1.5)]
	for i: int in trees.size():
		var t: Vector3 = base + trees[i]
		var tall: float = 1.0 + 0.35 * float(i % 3) - (0.35 if i > 0 else -0.3)
		kit.frustum(t, Vector3.UP, tall * 0.6, 0.09, 0.07, 6, TRUNK)
		kit.ellipsoid(t + Vector3(0.0, tall * 0.6 + 0.35, 0.0), Vector3(0.45, 0.42, 0.45) * (0.8 + 0.1 * float(i % 3)),
				4, 8, TREE_GREEN if i % 2 == 0 else TREE_DARK, Basis.IDENTITY, 0.12, i + 1)
	# The dome: glass band low down, ribs and rings over the top.
	var ribs: int = 12
	var rings: int = 5
	for k: int in ribs:
		var a: float = TAU * float(k) / float(ribs)
		var prev: Vector3 = base + Vector3(cos(a), 0.0, sin(a)) * r
		for j: int in rings:
			var phi: float = PI * 0.5 * float(j + 1) / float(rings)
			var p: Vector3 = base + Vector3(cos(a) * cos(phi) * r, sin(phi) * r * 0.85, sin(a) * cos(phi) * r)
			kit.bar(prev, p, 0.05, DOME_FRAME)
			prev = p
	for j2: int in rings - 1:
		var phi2: float = PI * 0.5 * float(j2 + 1) / float(rings)
		kit.torus(base + Vector3(0.0, sin(phi2) * r * 0.85, 0.0), Vector3.UP, cos(phi2) * r, 0.03, 24, 3, DOME_FRAME)
	kit.shininess = 0.9
	kit.frustum(base, Vector3.UP, sin(PI * 0.1) * r * 0.85, r, cos(PI * 0.1) * r, 24, DOME_GLASS, false, false)
	kit.shininess = 0.0
	kit.ellipsoid(base + Vector3(0.0, r * 0.85, 0.0), Vector3(0.14, 0.1, 0.14), 3, 8, MOTHER_GOLD)


static func _mother_bridge(kit: MeshKit) -> void:
	var deck: float = MOTHER_DECK_Y
	_platform(kit, MOTHER_STATIONS, deck, MOTHER_BRIDGE_FRONT, 7.95, MOTHER_BRIDGE_TOP, MOTHER_TEAL_DARK, DECK_A, DECK_B)
	var wq: float = _half_width_at(MOTHER_STATIONS, MOTHER_BRIDGE_FRONT) * 0.93 - WALL
	# A white rail along the bridge front (gap for the stairs).
	for sx: float in [-1.0, 1.0]:
		kit.bar(Vector3(sx * (wq - 0.1), MOTHER_BRIDGE_TOP + 0.45, MOTHER_BRIDGE_FRONT + 0.05),
				Vector3(sx * 0.55, MOTHER_BRIDGE_TOP + 0.45, MOTHER_BRIDGE_FRONT + 0.05), 0.05, MOTHER_WHITE)
		for k: int in 5:
			var x: float = sx * lerpf(0.55, wq - 0.1, float(k) / 4.0)
			kit.bar(Vector3(x, MOTHER_BRIDGE_TOP, MOTHER_BRIDGE_FRONT + 0.05),
					Vector3(x, MOTHER_BRIDGE_TOP + 0.45, MOTHER_BRIDGE_FRONT + 0.05), 0.035, MOTHER_WHITE)
	for k2: int in 6:
		var y: float = lerpf(deck, MOTHER_BRIDGE_TOP, float(k2 + 1) / 7.0)
		kit.box(Vector3(0.0, y - 0.04, MOTHER_BRIDGE_FRONT - 1.2 + float(k2) * 0.2), Vector3(1.0, 0.08, 0.22), DECK_B)
	# The Recycler's plate, the trash hatch.
	kit.disc(Vector3(0.45, MOTHER_BRIDGE_TOP + 0.006, 5.4), Vector3.UP, 0.55, 16, MOTHER_GOLD)
	kit.box(Vector3(0.95, MOTHER_BRIDGE_TOP + 0.02, 6.75), Vector3(1.0, 0.04, 0.95), HATCH)
	_crane_plate(kit, MOTHER_CRANE_MOUNT)
	# Two wind turbine towers and the uplink tower behind you.
	for t: Vector3 in MOTHER_TURBINES:
		kit.frustum(Vector3(t.x, MOTHER_BRIDGE_TOP, t.z), Vector3.UP, t.y - MOTHER_BRIDGE_TOP, 0.14, 0.08, 8, MOTHER_WHITE)
		kit.ellipsoid(t + Vector3(0.0, 0.0, 0.05), Vector3(0.18, 0.18, 0.4), 4, 8, MOTHER_WHITE)
	kit.frustum(Vector3(0.0, MOTHER_BRIDGE_TOP, MOTHER_UPLINK.z), Vector3.UP, MOTHER_UPLINK.y - MOTHER_BRIDGE_TOP,
			0.3, 0.16, 8, MOTHER_TEAL)
	kit.torus(Vector3(0.0, MOTHER_BRIDGE_TOP + 1.2, MOTHER_UPLINK.z), Vector3.UP, 0.26, 0.04, 10, 3, MOTHER_GOLD)
	# A sleek console at the helm with glowing screens.
	kit.box(Vector3(-0.6, MOTHER_BRIDGE_TOP + 0.45, 5.25), Vector3(0.9, 0.9, 0.35), MOTHER_WHITE)
	kit.box(Vector3(-0.6, MOTHER_BRIDGE_TOP + 0.85, 5.4), Vector3(0.8, 0.3, 0.04), GLASS, Basis(Vector3.RIGHT, -0.5))
	kit.box(Vector3(-0.6, MOTHER_BRIDGE_TOP + 0.86, 5.42), Vector3(0.3, 0.16, 0.005), PAD_LIGHT, Basis(Vector3.RIGHT, -0.5))


## A tall cloth wing sail with stripes, fixed to a mast (it billows in place).
static func _wing_sail(kit: MeshKit, mast_z: float, bottom_y: float, top_y: float, length: float) -> void:
	var point := func(s: float, t: float) -> Vector3:
		return Vector3(0.0, lerpf(bottom_y, top_y, t), mast_z + 0.08 + s * length * (1.0 - t * 0.55))
	var paint := func(_s: float, t: float) -> Color:
		return WING_STRIPE if absf(t - 0.33) < 0.04 or absf(t - 0.66) < 0.04 else WING_SAIL
	var flex := func(s: float, t: float) -> Vector2:
		return Vector2((1.0 - (1.0 - s) * (1.0 - s)) * sin(PI * t), 0.0)
	kit.cloth(point, paint, flex, 8, 10, Vector3.RIGHT)


## Three white blades round a gold hub (turns around Z).
static func _turbine_rotor() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.8
	kit.ellipsoid(Vector3.ZERO, Vector3(0.14, 0.14, 0.2), 4, 8, MOTHER_GOLD)
	kit.shininess = 0.2
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var dir := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-sin(a), cos(a), 0.0)
		kit.quad(dir * 0.1 + side * 0.09, dir * 1.4 + side * 0.04, dir * 1.4 - side * 0.03, dir * 0.1 - side * 0.07,
				MOTHER_WHITE, Vector3.FORWARD)
		kit.quad(dir * 0.1 - side * 0.07, dir * 1.4 - side * 0.03, dir * 1.4 + side * 0.04, dir * 0.1 + side * 0.09,
				MOTHER_WHITE, Vector3.BACK)
		kit.box(dir * 1.3, Vector3(0.1, 0.1, 0.03), FLAG_RED, Basis(Vector3.BACK, a))
	return kit.commit()


## The big uplink dish that talks to the laser satellite (turns slowly).
static func _uplink_dish() -> ArrayMesh:
	var kit := MeshKit.new()
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(50.0))
	kit.shininess = 0.5
	var profile := PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.55, 0.12), Vector2(0.95, 0.34), Vector2(1.05, 0.42)])
	kit.xform = Transform3D(tilt, Vector3(0.0, 0.25, 0.0))
	kit.lathe(Vector3.ZERO, Vector3.UP, profile, 18, PackedColorArray([MOTHER_WHITE, MOTHER_WHITE, MOTHER_TEAL]), true, false)
	kit.bar(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.0), 0.04, MOTHER_GOLD)
	kit.ellipsoid(Vector3(0.0, 0.92, 0.0), Vector3(0.08, 0.08, 0.08), 3, 6, FLAG_RED)
	kit.xform = Transform3D.IDENTITY
	kit.frustum(Vector3(0.0, -0.1, 0.0), Vector3.UP, 0.35, 0.14, 0.1, 8, MOTHER_TEAL_DARK)
	return kit.commit()
