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
	## More rigid wing sails (Phase 5.5 ships): they turn with the boom.
	var extra_booms: Array[ArrayMesh] = []
	var extra_boom_pivots := PackedVector3Array()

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
## Phase 6 deck details: iron nail heads, rain/sea water sloshing in the bilge.
const NAIL := Color("4a3a30")
const PUDDLE := Color("8fd0ea")
const PUDDLE_LIGHT := Color("d8f3fb")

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
	if ShipModels.is_ship(model_id):
		return ShipModels.build(model_id)
	push_warning("BoatModels: unknown model '%s', using the Leaky Dinghy." % model_id)
	return _leaky_dinghy()


# =============================================================================
# Deck maps (Phase 5.5): where you can walk on each boat
# =============================================================================

## Where you can walk on a boat (see DeckMap): the deck inside the hull, the
## rail around it, raised decks and stairs, and the solid things on deck.
## Built from the same numbers as the model, so the map matches the art.
## (The Recycler, crane and other gear that change with upgrades are added
## by the DeckWalker from the real nodes.)
static func deck_map(model_id: StringName) -> DeckMap:
	if ShipModels.is_ship(model_id):
		return ShipModels.deck_map(model_id)
	var m := DeckMap.new()
	m.wall = WALL
	match model_id:
		&"fishing_skiff":
			m.stations = SKIFF_STATIONS
			m.floor_y = SKIFF_DECK_Y
			m.bow_trim = 0.5
			m.stern_trim = 0.06
			var d: float = SKIFF_DECK_Y
			m.add_block(Vector2(0.0, -1.8), Vector2(0.96, 0.72), d + 0.52) # bow locker
			m.add_block(Vector2(-0.55, -0.4), Vector2(0.38, 0.3), d + 0.295) # cool box
			m.add_block(Vector2(0.0, SKIFF_MAST_Z), Vector2(0.16, 0.16), SKIFF_MAST_HEIGHT)
			m.center = Vector3(0.0, d, 0.25)
		&"trawler":
			m.stations = TRAWLER_STATIONS
			m.floor_y = TRAWLER_DECK_Y
			m.rail_extra = 0.38
			m.bow_trim = 0.6
			m.stern_trim = 0.06
			var d: float = TRAWLER_DECK_Y
			m.add_block(Vector2(0.0, (HOUSE_FRONT + HOUSE_BACK) * 0.5),
					Vector2(HOUSE_HALF_WIDTH * 2.0 + 0.18, HOUSE_BACK - HOUSE_FRONT + 0.22), HOUSE_ROOF + 0.05)
			# The helm platform at the stern and its step.
			m.add_area(-0.95, 2.12, 0.35, 3.1, HELM_TOP, HELM_TOP)
			m.add_area(-0.6, 1.93, 0.0, 2.13, d + 0.16, d + 0.16)
			m.add_block(Vector2(0.65, 2.45), Vector2(0.5, 0.44), d + 0.46) # trawl winch
			m.add_block(Vector2(0.0, -2.9), Vector2(0.5, 0.3), d + 0.27) # anchor winch
			m.add_block(Vector2(-0.78, 0.75), Vector2(0.5, 0.8), d + 0.44) # fish crates
			m.center = Vector3(0.1, d, 0.4)
		_:
			m.stations = DINGHY_STATIONS
			m.floor_y = DECK_Y
			m.bow_trim = 0.3
			m.stern_trim = 0.05
			# The two seats are low enough to step onto.
			for seat_z: float in [-0.3, 1.05]:
				m.add_block(Vector2(0.0, seat_z), Vector2(1.6, 0.24), 0.285)
			m.add_block(Vector2(0.0, MAST_Z), Vector2(0.16, 0.16), DECK_Y + 2.5)
			m.center = Vector3(0.0, DECK_Y, 0.35)
	m.seal()
	return m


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
	_interior_trim(kit, DINGHY_STATIONS, DECK_Y, 6, WOOD_DARK, HULL_TEAL, 0.36)
	# The "leaky" part: a shiny puddle sloshing up by the bow.
	kit.shininess = 0.9
	kit.ellipsoid(Vector3(0.12, DECK_Y + 0.002, -1.0), Vector3(0.2, 0.006, 0.13), 4, 14, PUDDLE)
	kit.ellipsoid(Vector3(0.07, DECK_Y + 0.005, -1.03), Vector3(0.07, 0.005, 0.035), 3, 10, PUDDLE_LIGHT)
	kit.shininess = 0.0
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

## Phase 6 deck painting: curved ribs up the inner walls every `rib_gap` m,
## a painted stripe just under the rim, and iron nail heads where the deck
## planks cross each frame. Makes the inside read as a real wooden boat.
static func _interior_trim(kit: MeshKit, stations: Array[Vector4], deck_y: float, strips: int,
		rib: Color, stripe: Color, rib_gap: float) -> void:
	var n: int = stations.size()
	var z_bow: float = stations[0].x
	var z_stern: float = stations[n - 1].x
	# Ribs (not in the narrow bow, where they'd crowd together).
	var z: float = lerpf(z_bow, z_stern, 0.22)
	while z < z_stern - 0.12:
		var st: Vector4 = _station_at(stations, z)
		for sgn: float in [-1.0, 1.0]:
			var top := Vector3(sgn * (maxf(st.y - WALL, 0.0) - 0.022), st.z + RIM_H - 0.02, z)
			var bottom := Vector3(sgn * (_deck_half_width(st) - 0.01), deck_y + 0.01, z)
			kit.bar(bottom, top, 0.035, rib)
		z += rib_gap
	# Painted stripe: a band down the inside of the wall, just under the rim.
	for i: int in n - 1:
		var s0: Vector4 = stations[i]
		var s1: Vector4 = stations[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var lift := Vector3(-sgn * 0.004, 0.0, 0.0)
			var t0 := Vector3(sgn * maxf(s0.y - WALL, 0.0), s0.z + RIM_H, s0.x)
			var t1 := Vector3(sgn * maxf(s1.y - WALL, 0.0), s1.z + RIM_H, s1.x)
			var b0 := Vector3(sgn * _deck_half_width(s0), deck_y, s0.x)
			var b1 := Vector3(sgn * _deck_half_width(s1), deck_y, s1.x)
			var m0: Vector3 = t0 + (b0 - t0).normalized() * 0.07
			var m1: Vector3 = t1 + (b1 - t1).normalized() * 0.07
			var u0: Vector3 = t0 + (b0 - t0).normalized() * 0.02
			var u1: Vector3 = t1 + (b1 - t1).normalized() * 0.02
			kit.quad(u0 + lift, u1 + lift, m1 + lift, m0 + lift, stripe, Vector3(-sgn, 0.3, 0.0))
	# Nail heads where each plank crosses a frame (the inner stations).
	for i: int in range(1, n - 1):
		var st: Vector4 = stations[i]
		var w: float = _deck_half_width(st)
		for k: int in strips:
			var x: float = lerpf(-w, w, (float(k) + 0.5) / float(strips))
			kit.box(Vector3(x, deck_y + 0.003, st.x), Vector3(0.02, 0.006, 0.02), NAIL)


## A hull cross-section at any z (all four station numbers interpolated).
static func _station_at(stations: Array[Vector4], z: float) -> Vector4:
	for i: int in stations.size() - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		if z >= a.x and z <= b.x:
			return a.lerp(b, (z - a.x) / (b.x - a.x))
	return stations[0]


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
	if ShipModels.is_ship(model_id):
		return ShipModels.perches(model_id)
	var stations: Array[Vector4] = DINGHY_STATIONS
	var rail_extra: float = 0.0
	match model_id:
		&"fishing_skiff":
			stations = SKIFF_STATIONS
		&"trawler":
			stations = TRAWLER_STATIONS
			rail_extra = 0.38 # they sit on the yellow railing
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
	_interior_trim(kit, SKIFF_STATIONS, SKIFF_DECK_Y, 8, SKIFF_NAVY, SKIFF_BLUE, 0.45)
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
	_interior_trim(kit, TRAWLER_STATIONS, TRAWLER_DECK_Y, 10, WOOD_DARK, TRAWLER_GREEN, 0.55)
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


# Drone pad paint (the pads themselves are drawn by _drone_pad above).
const PAD_GREY := Color("5b6874")
const PAD_YELLOW := Color("ffd23f")
const PAD_LIGHT := Color("7dff6a")

# Tiers 4-10 (the modern ships) live in ShipModels.
