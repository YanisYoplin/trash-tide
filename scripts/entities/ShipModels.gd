class_name ShipModels
extends RefCounted
## The modern ships (tiers 4-10), from the Cleanup Barge to the two
## crew ships: Harbor Sentinel and Horizon.
## Original designs, built from code like the small boats (BoatModels).
##
## They all share one layout, so they're easy to walk around:
##   * a long open WORKING DECK up front: drone pads, crane spots, depth charge
##     racks along both rails, and tall rigid wing sails on masts
##   * a white DECKHOUSE at the stern. Its roof is the BRIDGE DECK where you
##     steer (the helm lever), with the Recycler, the trash pile and a
##     wheelhouse behind you
##   * a STAIR from the working deck up to the bridge deck
## Each ship adds its own look on top: hazard paint, twin wings, greenhouse
## domes, funnels, wind turbines, the laser uplink dish.
##
## One Plan per ship holds every number. The model, the deck map (where you
## can walk), the seagull perches AND the gear spots in data/boats/*.tres
## (tools/make_default_data.gd copies them from layout()) all come from the
## same Plan, so they always match.
##
## Conventions as BoatModels: bow toward -Z, +X starboard, y = 0 the water.
## Pure (no nodes, no autoloads): the tests and the data maker use it too.

## Every modern ship, smallest first.
const IDS: Array[StringName] = [&"cleanup_barge", &"eco_clipper", &"mothership", &"tidebreaker", &"ocean_ark",
		&"harbor_sentinel", &"horizon"]
## The stair up to the bridge deck: half its width, and how long it runs for
## each metre it climbs.
const STAIR_HALF_WIDTH: float = 0.45
const STAIR_RUN: float = 1.2
## Shared by the visible planks/railings and the walking map.
const HOUSE_SECTIONS: int = 8
const STAIR_RAIL_X: float = STAIR_HALF_WIDTH + 0.04
const STAIR_RAIL_HEIGHT: float = 0.9
const BRIDGE_RAIL_HEIGHT: float = 0.5
const BRIDGE_RAIL_INSET: float = 0.05
const BRIDGE_RAIL_SIDE: float = 0.07
const BRIDGE_OPENING: float = STAIR_HALF_WIDTH + 0.05
## The helm lever's knob, seen from its pivot (the deckhand holds it), and
## where you stand beside it.
const HELM_KNOB := Vector3(0.0, 0.86, -0.4)
const STAND_OFFSET := Vector3(-0.35, 0.0, -0.4)
## Gear sizes on deck (crane plate, drone pad, rack inset from the rail).
const PAD_RADIUS: float = 0.55
const RACK_INSET: float = 0.33

# Paint (sRGB). Art constants, not gameplay tuning.
const WHITE := Color("f6f7f2")
const STEEL_A := Color("a3b3bf")
const STEEL_B := Color("95a7b5")
const GOLD := Color("f1c84c")
const INK := Color("2b2a33")
const LEAF := Color("5cbf5a")
const LEAF_DARK := Color("2f8f4a")
const ORANGE := Color("ff8a2b")
const SCREEN := Color("7dff6a")
const NAV_RED := Color("e8402f")
const NAV_GREEN := Color("3fd16a")
const DOME_FRAME := Color("e9eef2")
const DOME_GLASS := Color("9fe3e6")
const SOIL := Color("6b4a2e")
const TRUNK := Color("8f5b35")
const CONTAINER_COLORS: Array[Color] = [Color("e8643a"), Color("2fa3b5"), Color("ffcf3f"), Color("c8432f")]


## Every number behind one ship.
class Plan:
	extends RefCounted
	var id: StringName
	# The hull: half length and half width (m), the gunwale's height
	# mid-ships, how much higher it sweeps up at the bow, how deep the keel
	# goes, and a blunt (barge) or a sharp bow.
	var half_length: float = 5.0
	var half_width: float = 2.0
	var freeboard: float = 1.0
	var sheer: float = 0.4
	var keel: float = 0.8
	var blunt: bool = false
	var deck_y: float = 0.3
	var stations: Array[Vector4] = []
	# Paint: the band along the gunwale, the stripe under it, the topsides,
	# the waterline band and the bottom; the gunwale cap; the deck plates;
	# the inside of the bulwark; the railings.
	var band := Color.WHITE
	var stripe := Color.WHITE
	var hull := Color.WHITE
	var boot := Color.WHITE
	var bottom := Color.WHITE
	var rim := Color.WHITE
	var deck_a := Color.WHITE
	var deck_b := Color.WHITE
	var inner := Color.WHITE
	var rail_color := Color.WHITE
	var rail_h: float = 0.45
	# The deckhouse (from house_front to the stern): how many levels, how
	# tall each is; its paint and trim. The wheelhouse on the bridge deck.
	var house_front: float = 0.0
	var levels: int = 1
	var level_h: float = 1.15
	var house := WHITE
	var trim := Color.WHITE
	var cabin_front: float = 0.0
	var cabin_back: float = 0.0
	var cabin_half_width: float = 1.0
	var cabin_h: float = 1.15
	var helm_z: float = 0.0
	# Pivot of each wing sail (at water height; the pennant flies on the first).
	# These also position the solid mast and its foot on deck.
	var wings := PackedVector3Array()
	var crew_stations := PackedVector3Array()
	var wing_base: float = 2.2
	var wing_height: float = 4.5
	var wing_chord: float = 1.6
	var wing_color := WHITE
	var wing_band := Color.WHITE
	var wing_flap := Color.WHITE
	# Gear spots (boat space). Racks are listed by z (starboard; they sit
	# against the rail and the port side mirrors them).
	var pads := PackedVector3Array()
	var cranes := PackedVector3Array()
	var crane_scale: float = 1.0
	var rack_z := PackedFloat32Array()
	var recycler := Vector3.ZERO
	var pile := Vector3.ZERO
	var pile_radius: float = 0.45
	var has_booms: bool = false
	var boom_mount_z: float = 0.0
	var has_uplink: bool = false
	var uplink := Vector3.ZERO
	var radar := Vector3.ZERO
	var has_radar: bool = false
	# Looks: greenhouse domes (x, y, z of the base, radius), wind turbine
	# hubs, funnels (x, height, z), containers (x, z, length, color index),
	# orange lifeboats on the house sides, leaf logos, hazard stripes.
	var domes := PackedVector4Array()
	var turbines := PackedVector3Array()
	var funnels := PackedVector3Array()
	var funnel_color := Color.WHITE
	var funnel_band := Color.WHITE
	var containers := PackedVector4Array()
	var lifeboats: bool = false
	var leaf_logo: bool = false
	var hazard: bool = false
	# Where you land after falling overboard (main deck).
	var center := Vector3.ZERO

	func bridge_y() -> float:
		return deck_y + float(levels) * level_h

	func cabin_top() -> float:
		return bridge_y() + cabin_h

	func stern_z() -> float:
		return stations[stations.size() - 1].x

	func stair_bottom() -> float:
		return house_front - (bridge_y() - deck_y) * STAIR_RUN

	func helm() -> Vector3:
		return Vector3(0.0, bridge_y(), helm_z)


# =============================================================================
# The public face: is it a ship, its model, deck map, perches, gear spots
# =============================================================================

static func is_ship(model_id: StringName) -> bool:
	return IDS.has(model_id)


static func plan(model_id: StringName) -> Plan:
	var p: Plan
	match model_id:
		&"eco_clipper":
			p = _clipper_plan()
		&"mothership":
			p = _mothership_plan()
		&"tidebreaker":
			p = _tidebreaker_plan()
		&"ocean_ark":
			p = _ark_plan()
		&"harbor_sentinel":
			p = _sentinel_plan()
		&"horizon":
			p = _horizon_plan()
		_:
			p = _barge_plan()
	p.id = model_id
	return p


## The defaults for the data maker. Play reads the saved BoatDef, so the
## sailing numbers can still be tuned in the Inspector like the older ships.
static func crew_boat(id: StringName) -> BoatDef:
	var sentinel: bool = id == &"harbor_sentinel"
	if not sentinel and id != &"horizon":
		return null
	var d := BoatDef.new()
	d.boat_id = id
	d.model_builder = id
	d.display_name = "Harbor Sentinel" if sentinel else "Horizon"
	d.tier = 9 if sentinel else 10
	var spots: Dictionary = layout(id)
	for key: String in spots:
		d.set(key, spots[key])
	d.waterline_bow_pinch = 0.3 if sentinel else 0.5
	d.waterline_center_offset = -0.12
	# A long bow travels a long way even in a shallow turn. Dampen the
	# old hull's rocking quickly after a swap so the flight deck stays dry.
	d.heave_frequency = 0.8 if sentinel else 0.75
	d.tilt_frequency = 2.0
	d.damping_ratio = 1.0
	d.pitch_scale = 0.35
	d.roll_scale = 0.4
	d.max_tilt_deg = 1.0
	d.idle_rock_deg = 0.2
	d.camera_zoom = 5.6 if sentinel else 6.0
	d.tool_slots = 8
	d.max_speed = 11.5 if sentinel else 12.5
	d.reverse_speed = 2.4 if sentinel else 2.6
	d.acceleration = 2.6 if sentinel else 2.8
	d.coast_drag = 0.8
	d.brake = 4.0 if sentinel else 4.3
	d.turn_rate_deg = 20.0 if sentinel else 22.0
	d.turn_rate_still_deg = 9.0 if sentinel else 10.0
	d.turn_full_speed = 2.6
	d.turn_response = 2.2
	d.keel_grip = 8.5 if sentinel else 9.0
	d.footprint_inset = 0.24
	d.plough_max_cell = 32
	d.plough_rate = 1200.0 if sentinel else 1600.0
	d.plough_speed_keep = 0.8 if sentinel else 0.85
	d.plough_clearance = 1.2
	d.plough_reach_cells = 16
	return d


## The gear spots for data/boats/<id>.tres (BoatDef field -> value).
static func layout(model_id: StringName) -> Dictionary:
	var p: Plan = plan(model_id)
	var b: float = p.bridge_y()
	var racks := PackedVector3Array()
	for z: float in p.rack_z:
		racks.append(Vector3(_deck_hw(p, z) - RACK_INSET, p.deck_y, z))
	var to_recycler: Vector3 = (p.recycler - p.pile).normalized()
	var hw_boom: float = BoatModels._half_width_at(p.stations, p.boom_mount_z)
	return {
		"hull_half_length": p.half_length, "hull_half_width": p.half_width,
		"waterline_half_length": p.half_length * 0.96, "waterline_half_width": p.half_width * 0.92,
		"recycler_mount": p.recycler + Vector3(0.0, 0.01, 0.0),
		"hold_pile_center": p.pile + Vector3(0.0, 0.04, 0.0), "hold_pile_radius": p.pile_radius,
		"stand_position": p.helm() + STAND_OFFSET, "crew_stations": p.crew_stations,
		"crane_mounts": p.cranes, "crane_scale": p.crane_scale, "charge_mounts": racks,
		"conveyor_start": p.pile + to_recycler * (p.pile_radius * 0.8) + Vector3(0.0, 0.05, 0.0),
		"conveyor_end": p.recycler - to_recycler * 0.55 + Vector3(0.0, 0.05 + b - p.recycler.y, 0.0),
		"drone_pads": p.pads,
		"boom_mount": Vector3(hw_boom - 0.08, 0.0, p.boom_mount_z), "has_boom_mounts": p.has_booms,
		"uplink_mount": p.uplink, "has_uplink": p.has_uplink,
	}


## Where you can walk on a ship (see DeckMap).
static func deck_map(model_id: StringName) -> DeckMap:
	var p: Plan = plan(model_id)
	var m := DeckMap.new()
	m.wall = BoatModels.WALL
	m.stations = p.stations
	m.floor_y = p.deck_y
	m.rail_extra = p.rail_h
	m.bow_trim = p.half_length * 0.1
	m.stern_trim = 0.06
	var b: float = p.bridge_y()
	# Sample the same cross-sections as _house. The roof is wider than
	# the lower working deck and tapers towards the stern.
	m.bridge_front = p.house_front
	m.bridge_back = p.stern_z()
	m.bridge_y = b
	m.stair_half_width = STAIR_HALF_WIDTH
	for i: int in HOUSE_SECTIONS + 1:
		var z: float = lerpf(p.house_front, p.stern_z(), float(i) / float(HOUSE_SECTIONS))
		m.bridge_widths.append(_house_width(p, z))
	var posts: PackedVector3Array = _bridge_posts(p)
	for i: int in posts.size() - 1:
		m.add_guard(posts[i], posts[i + 1])
	m.add_guard(Vector3(STAIR_RAIL_X, p.deck_y + STAIR_RAIL_HEIGHT, p.stair_bottom()),
			Vector3(STAIR_RAIL_X, b + STAIR_RAIL_HEIGHT, p.house_front))
	m.add_area(-STAIR_HALF_WIDTH, p.stair_bottom(), STAIR_HALF_WIDTH, p.house_front, p.deck_y, b)
	# Solid things: the wheelhouse, the helm console, the wing masts, domes,
	# funnels, turbine towers, the uplink tower, containers.
	m.add_block(Vector2(0.0, (p.cabin_front + p.cabin_back) * 0.5),
			Vector2(p.cabin_half_width * 2.0 + 0.1, p.cabin_back - p.cabin_front + 0.1), p.cabin_top())
	m.add_block(Vector2(0.0, p.helm_z + 0.05), Vector2(0.5, 0.32), b + 0.55)
	for mast: Vector3 in p.wings:
		m.add_block(Vector2(mast.x, mast.z), Vector2(0.3, 0.3), p.deck_y + p.wing_base + p.wing_height)
	for d: Vector4 in p.domes:
		m.add_block(Vector2(d.x, d.z), Vector2.ONE * d.w * 1.7, d.y + d.w)
	for f: Vector3 in p.funnels:
		m.add_block(Vector2(f.x, f.z), Vector2(0.9, 1.25), _on_top(p, f.x, f.z) + f.y)
	for t: Vector3 in p.turbines:
		if _on_top(p, t.x, t.z) < p.cabin_top():
			m.add_block(Vector2(t.x, t.z), Vector2(0.4, 0.4), t.y)
	if p.has_uplink and _on_top(p, p.uplink.x, p.uplink.z) < p.cabin_top():
		m.add_block(Vector2(p.uplink.x, p.uplink.z), Vector2(0.6, 0.6), p.uplink.y)
	for c: Vector4 in p.containers:
		m.add_block(Vector2(c.x, c.y), Vector2(1.0, c.z), p.deck_y + 1.0)
	m.center = p.center
	# The way from the working deck to the helm: the foot and the top of the stair.
	m.waypoints = PackedVector3Array([Vector3(0.0, p.deck_y, p.stair_bottom() - 0.35),
			Vector3(0.0, b, p.house_front + 0.35)])
	m.seal()
	return m


## Where seagulls like to sit: the bow, both rails, the stern rail, the
## wheelhouse roof and the top of the first wing mast.
static func perches(model_id: StringName) -> PackedVector3Array:
	var p: Plan = plan(model_id)
	var out := PackedVector3Array()
	var bow: Vector4 = p.stations[0]
	out.append(Vector3(0.0, bow.z + BoatModels.RIM_H, bow.x + 0.1))
	var z: float = -p.half_length * 0.3
	var side: float = BoatModels._half_width_at(p.stations, z) - BoatModels.WALL * 0.5
	var rail: float = BoatModels._gunwale_at(p.stations, z) + BoatModels.RIM_H + p.rail_h
	out.append(Vector3(side, rail, z))
	out.append(Vector3(-side, rail, z + 0.6))
	out.append(Vector3(p.cabin_half_width * 0.5, p.cabin_top() + 0.08, (p.cabin_front + p.cabin_back) * 0.5))
	if not p.wings.is_empty():
		out.append(p.wings[0] + Vector3.UP * (p.deck_y + p.wing_base + p.wing_height + 0.34))
	return out


## The model in parts: the hull (everything still), the first wing sail as
## the "boom" (it swings with the wind) plus the other wings, the pennant,
## the helm lever as the "rudder" (it swings when you steer) and spinners.
static func build(model_id: StringName) -> BoatModels.Parts:
	var p: Plan = plan(model_id)
	var parts := BoatModels.Parts.new()
	var kit := MeshKit.new()
	_hull(kit, p)
	BoatModels._interior(kit, p.stations, p.deck_y, 14, p.inner, p.deck_a, p.deck_b)
	_deck_lines(kit, p)
	BoatModels._railing(kit, p.stations, -p.half_length * 0.86, p.house_front, ceili(p.half_length * 1.5), p.rail_h,
			p.rail_color)
	_house(kit, p)
	_bridge_rail(kit, p)
	_stair(kit, p)
	_cabin(kit, p)
	_helm_console(kit, p)
	_gear_spots(kit, p)
	_bow_gear(kit, p)
	for mast: Vector3 in p.wings:
		kit.xform = Transform3D(Basis.IDENTITY, mast)
		_wing_mast(kit, p)
	kit.xform = Transform3D.IDENTITY
	for feet: Vector3 in p.crew_stations:
		_crew_mark(kit, feet, p.trim)
	if not p.crew_stations.is_empty():
		_stern_gallery(kit, p)
	if p.id == &"harbor_sentinel":
		_lightship(kit, p, parts)
	elif p.id == &"horizon":
		_sunrise(kit, p, parts)
	for d: Vector4 in p.domes:
		_dome(kit, Vector3(d.x, d.y, d.z), d.w, p.trim)
	for f: Vector3 in p.funnels:
		_funnel(kit, Vector3(f.x, _on_top(p, f.x, f.z), f.z), f.y, p.funnel_color, p.funnel_band)
	for c: Vector4 in p.containers:
		_container(kit, Vector3(c.x, p.deck_y, c.y), c.z, CONTAINER_COLORS[int(c.w) % CONTAINER_COLORS.size()])
	if p.lifeboats:
		_lifeboats(kit, p)
	if p.leaf_logo:
		_leaf_logos(kit, p)
	if p.hazard:
		_hazard_band(kit, p)
	if p.has_booms:
		BoatModels._boom_mount(kit, p.stations, p.boom_mount_z, -1.0)
		BoatModels._boom_mount(kit, p.stations, p.boom_mount_z, 1.0)
	for t: Vector3 in p.turbines:
		_turbine_tower(kit, p, t)
	if p.has_uplink:
		_uplink_tower(kit, p)
	if p.has_radar:
		_radar_mast(kit, p)
	parts.hull = kit.commit()
	# The wings: the first is the boom, the rest follow it.
	var wing: ArrayMesh = _wing(p)
	parts.boom = wing
	parts.boom_pivot = p.wings[0]
	for k: int in range(1, p.wings.size()):
		parts.extra_booms.append(wing)
		parts.extra_boom_pivots.append(p.wings[k])
	parts.pennant_pivot = p.wings[0] + Vector3.UP * (p.deck_y + p.wing_base + p.wing_height + 0.3)
	parts.pennant = BoatModels._pennant(1.2 + p.half_length * 0.06, 0.18, p.wing_band, p.trim)
	parts.rudder_pivot = p.helm()
	parts.rudder = _helm_lever()
	parts.tiller_handle = HELM_KNOB
	if p.has_radar:
		parts.add_spinner(_radar(p.trim), p.radar + Vector3(0.0, 0.62, 0.0), Vector3.UP, 0.45)
	for t: Vector3 in p.turbines:
		parts.add_spinner(_turbine_rotor(), t + Vector3(0.0, 0.0, 0.3), Vector3.BACK, 0.55)
	if p.has_uplink:
		parts.add_spinner(_uplink_dish(p.trim), p.uplink, Vector3.UP, 0.05)
	return parts


# =============================================================================
# The ship plans
# =============================================================================

## Tier 4: a modern steel workboat. Teal and hazard yellow, a low deckhouse
## with a little wheelhouse and radar, one wing sail, three drone pads.
static func _barge_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 5.6
	p.half_width = 2.5
	p.freeboard = 0.95
	p.sheer = 0.3
	p.keel = 0.6
	p.blunt = true
	p.deck_y = 0.3
	p.band = Color("1d5a66")
	p.stripe = Color("ffcf3f")
	p.hull = Color("2a7d8c")
	p.boot = INK
	p.bottom = BoatModels.HULL_BOTTOM
	p.rim = Color("ffcf3f")
	p.deck_a = STEEL_A
	p.deck_b = STEEL_B
	p.inner = Color("1d5a66")
	p.rail_color = Color("ffcf3f")
	p.house_front = 1.6
	p.levels = 1
	p.level_h = 1.15
	p.trim = Color("2a7d8c")
	p.cabin_front = 4.3
	p.cabin_back = 5.3
	p.cabin_half_width = 1.2
	p.cabin_h = 1.1
	p.helm_z = 3.55
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, -1.5)])
	p.wing_base = 2.3
	p.wing_height = 4.4
	p.wing_chord = 1.7
	p.wing_band = Color("2fb5a8")
	p.wing_flap = Color("dce6ea")
	p.pads = PackedVector3Array([Vector3(-1.2, 0.3, -3.3), Vector3(1.2, 0.3, -3.3), Vector3(0.0, 0.3, -2.6)])
	p.cranes = PackedVector3Array([Vector3(1.55, 0.3, 0.9), Vector3(-1.55, 0.3, 0.9)])
	p.rack_z = PackedFloat32Array([-1.9, -0.6])
	p.recycler = Vector3(0.85, 1.45, 2.55)
	p.pile = Vector3(-0.85, 1.45, 2.5)
	p.has_radar = true
	p.radar = Vector3(0.5, 2.55, 4.8)
	p.hazard = true
	p.center = Vector3(0.0, 0.3, -0.68)
	p.stations = _stations(p)
	return p


## Tier 5: the Eco Clipper. Long, sleek and fast: kelp green with gold, two
## tall cream wing sails with leaf-green bands, a leaf on each bow, boom
## mounts at the bow shoulders.
static func _clipper_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 7.0
	p.half_width = 2.5
	p.freeboard = 1.0
	p.sheer = 0.55
	p.keel = 0.9
	p.deck_y = 0.35
	p.band = Color("f7ead0")
	p.stripe = GOLD
	p.hull = Color("2e6b4f")
	p.boot = Color("1f4a37")
	p.bottom = BoatModels.HULL_BOTTOM
	p.rim = GOLD
	p.deck_a = BoatModels.DECK_A
	p.deck_b = BoatModels.DECK_B
	p.inner = Color("1f4a37")
	p.rail_color = WHITE
	p.house_front = 2.6
	p.levels = 1
	p.level_h = 1.2
	p.trim = Color("2e6b4f")
	p.cabin_front = 5.3
	p.cabin_back = 6.6
	p.cabin_half_width = 1.2
	p.cabin_h = 1.15
	p.helm_z = 4.6
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, -0.6), Vector3(0.0, 0.0, -3.6)])
	p.wing_base = 2.0
	p.wing_height = 6.2
	p.wing_chord = 2.0
	p.wing_color = Color("fbf3e4")
	p.wing_band = LEAF
	p.wing_flap = Color("e6dcc6")
	p.pads = PackedVector3Array([Vector3(0.0, 0.35, -2.1), Vector3(-1.3, 0.35, -4.4), Vector3(1.3, 0.35, -4.4)])
	p.cranes = PackedVector3Array([Vector3(1.6, 0.35, 1.7), Vector3(-1.6, 0.35, 1.7)])
	p.rack_z = PackedFloat32Array([-2.6, -1.0])
	p.recycler = Vector3(0.9, 1.55, 3.55)
	p.pile = Vector3(-0.9, 1.55, 3.5)
	p.has_booms = true
	p.boom_mount_z = -5.0
	p.has_radar = true
	p.radar = Vector3(0.5, 2.7, 6.0)
	p.leaf_logo = true
	p.center = Vector3(0.0, 0.35, 0.1)
	p.stations = _stations(p)
	return p


## Tier 6: The Mothership. A gleaming white flagship: a greenhouse dome full
## of trees on the working deck, a two-level deckhouse, a helideck for drones
## on the wheelhouse roof, two wind turbines and the laser uplink dish.
static func _mothership_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 9.6
	p.half_width = 3.5
	p.freeboard = 1.15
	p.sheer = 0.6
	p.keel = 1.1
	p.deck_y = 0.45
	p.band = Color("2fb5a8")
	p.stripe = GOLD
	p.hull = WHITE
	p.boot = Color("1f7f78")
	p.bottom = BoatModels.HULL_BOTTOM
	p.rim = GOLD
	p.deck_a = BoatModels.DECK_A
	p.deck_b = BoatModels.DECK_B
	p.inner = Color("1f7f78")
	p.rail_color = WHITE
	p.house_front = 3.4
	p.levels = 2
	p.level_h = 1.15
	p.trim = Color("2fb5a8")
	p.cabin_front = 7.2
	p.cabin_back = 9.2
	p.cabin_half_width = 1.5
	p.cabin_h = 1.25
	p.helm_z = 5.8
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, -1.1), Vector3(0.0, 0.0, -7.0)])
	p.wing_base = 2.6
	p.wing_height = 6.8
	p.wing_chord = 2.2
	p.wing_band = Color("2fb5a8")
	p.wing_flap = Color("d9eef0")
	var ct: float = p.deck_y + 2.0 * 1.15 + 1.25
	p.pads = PackedVector3Array([Vector3(-1.3, 0.45, -7.9), Vector3(1.3, 0.45, -7.9),
			Vector3(-0.75, ct, 7.9), Vector3(0.75, ct, 7.9)])
	p.cranes = PackedVector3Array([Vector3(2.45, 0.45, 2.3), Vector3(-2.45, 0.45, 2.3), Vector3(2.35, 2.75, 6.9)])
	p.crane_scale = 1.25
	p.rack_z = PackedFloat32Array([-4.6, -2.8, -1.0])
	p.recycler = Vector3(1.1, 2.75, 4.4)
	p.pile = Vector3(-1.1, 2.75, 4.35)
	p.pile_radius = 0.5
	p.has_booms = true
	p.boom_mount_z = -6.9
	p.has_uplink = true
	p.uplink = Vector3(-2.35, 2.75 + 2.8, 8.7)
	p.domes = PackedVector4Array([Vector4(0.0, 0.45, -3.6, 1.9)])
	p.turbines = PackedVector3Array([Vector3(-1.2, ct + 1.9, 8.85), Vector3(1.2, ct + 1.9, 8.85)])
	p.lifeboats = true
	p.leaf_logo = true
	p.center = Vector3(0.0, 0.45, -0.3)
	p.stations = _stations(p)
	return p


## Tier 7: the Tidebreaker. A huge red-hulled cleanup icebreaker that shoves
## through anything: a two-level house with twin funnels, two wing sails,
## containers of gear on the working deck, six drone pads, four cranes.
static func _tidebreaker_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 11.6
	p.half_width = 4.1
	p.freeboard = 1.25
	p.sheer = 0.8
	p.keel = 1.3
	p.deck_y = 0.55
	p.band = INK
	p.stripe = WHITE
	p.hull = Color("d9472f")
	p.boot = INK
	p.bottom = Color("8f2f22")
	p.rim = WHITE
	p.deck_a = STEEL_A
	p.deck_b = STEEL_B
	p.inner = Color("8f2f22")
	p.rail_color = Color("ffcf3f")
	p.house_front = 4.2
	p.levels = 2
	p.level_h = 1.25
	p.trim = Color("1f3a5f")
	p.cabin_front = 8.4
	p.cabin_back = 11.0
	p.cabin_half_width = 2.2
	p.cabin_h = 1.3
	p.helm_z = 6.7
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, -1.2), Vector3(0.0, 0.0, -7.4)])
	p.wing_base = 2.6
	p.wing_height = 7.6
	p.wing_chord = 2.5
	p.wing_band = Color("d9472f")
	p.wing_flap = Color("dfe4e8")
	p.pads = PackedVector3Array([Vector3(-1.4, 0.55, -9.0), Vector3(1.4, 0.55, -9.0), Vector3(-1.4, 0.55, -4.4),
			Vector3(1.4, 0.55, -4.4), Vector3(-1.4, 0.55, 2.0), Vector3(1.4, 0.55, 2.0)])
	p.cranes = PackedVector3Array([Vector3(3.0, 0.55, 2.6), Vector3(-3.0, 0.55, 2.6), Vector3(2.9, 0.55, -4.4),
			Vector3(-2.9, 0.55, -4.4)])
	p.crane_scale = 1.4
	p.rack_z = PackedFloat32Array([-6.4, -3.0, 0.0])
	var b: float = p.deck_y + 2.0 * 1.25
	var ct: float = b + 1.3
	p.recycler = Vector3(1.3, b, 5.3)
	p.pile = Vector3(-1.3, b, 5.2)
	p.pile_radius = 0.55
	p.has_booms = true
	p.boom_mount_z = -8.4
	p.has_uplink = true
	p.uplink = Vector3(0.0, ct + 2.3, 10.4)
	p.has_radar = true
	p.radar = Vector3(-1.2, ct, 9.0)
	p.funnels = PackedVector3Array([Vector3(1.75, 2.0, 10.3), Vector3(-1.75, 2.0, 10.3)])
	p.funnel_color = Color("1f3a5f")
	p.funnel_band = Color("d9472f")
	p.containers = PackedVector4Array([Vector4(2.1, -1.5, 2.0, 0.0), Vector4(-2.1, -1.5, 2.0, 1.0)])
	p.lifeboats = true
	p.center = Vector3(0.0, 0.55, 0.2)
	p.stations = _stations(p)
	return p


## Tier 8: the Ocean Ark. A floating sanctuary: deep ocean blue with
## gold, a three-level house, TWO greenhouse domes, three wing sails, wind
## turbines, the uplink, a helideck, eight drone pads and four big cranes.
static func _ark_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 14.0
	p.half_width = 4.9
	p.freeboard = 1.35
	p.sheer = 0.8
	p.keel = 1.5
	p.deck_y = 0.62
	p.band = WHITE
	p.stripe = GOLD
	p.hull = Color("24527a")
	p.boot = Color("1a3a57")
	p.bottom = BoatModels.HULL_BOTTOM
	p.rim = GOLD
	p.deck_a = BoatModels.DECK_A
	p.deck_b = BoatModels.DECK_B
	p.inner = Color("1a3a57")
	p.rail_color = WHITE
	p.house_front = 5.2
	p.levels = 3
	p.level_h = 1.15
	p.trim = Color("2fb5a8")
	p.cabin_front = 10.4
	p.cabin_back = 13.4
	p.cabin_half_width = 2.6
	p.cabin_h = 1.4
	p.helm_z = 8.0
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, 0.2), Vector3(0.0, 0.0, -4.9), Vector3(0.0, 0.0, -11.0)])
	p.wing_base = 2.8
	p.wing_height = 8.2
	p.wing_chord = 2.6
	p.wing_band = GOLD
	p.wing_flap = Color("d9eef0")
	var b: float = p.deck_y + 3.0 * 1.15
	var ct: float = b + 1.4
	p.pads = PackedVector3Array([Vector3(-1.6, 0.62, -12.4), Vector3(1.6, 0.62, -12.4), Vector3(-3.0, 0.62, -4.9),
			Vector3(3.0, 0.62, -4.9), Vector3(-1.6, 0.62, 2.4), Vector3(1.6, 0.62, 2.4),
			Vector3(-0.9, ct, 11.4), Vector3(0.9, ct, 11.4)])
	p.cranes = PackedVector3Array([Vector3(3.4, 0.62, 3.0), Vector3(-3.4, 0.62, 3.0), Vector3(3.0, 0.62, -10.0),
			Vector3(-3.0, 0.62, -10.0)])
	p.crane_scale = 1.6
	p.rack_z = PackedFloat32Array([-8.0, -6.3, -2.0, 1.0])
	p.recycler = Vector3(1.4, b, 6.6)
	p.pile = Vector3(-1.4, b, 6.5)
	p.pile_radius = 0.6
	p.has_booms = true
	p.boom_mount_z = -10.4
	p.has_uplink = true
	p.uplink = Vector3(0.0, ct + 2.1, 12.8)
	p.has_radar = true
	p.radar = Vector3(-1.95, ct, 10.9)
	p.domes = PackedVector4Array([Vector4(0.0, 0.62, -7.6, 2.0), Vector4(0.0, 0.62, -2.6, 2.0)])
	p.turbines = PackedVector3Array([Vector3(-3.2, b + 3.6, 12.9), Vector3(3.2, b + 3.6, 12.9)])
	p.lifeboats = true
	p.leaf_logo = true
	p.center = Vector3(1.6, 0.62, 0.4)
	p.stations = _stations(p)
	return p


## Tier 9: a working lighthouse. A squared-off orange rescue bow, navy
## deckhouse roof, huge rubber fenders and a striped, revolving beacon.
static func _sentinel_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 14.9
	p.half_width = 5.5
	p.freeboard = 1.45
	p.sheer = 0.65
	p.keel = 1.65
	p.blunt = true
	p.deck_y = 0.7
	p.band = Color("152f50")
	p.stripe = WHITE
	p.hull = Color("f55822")
	p.boot = p.band
	p.bottom = INK
	p.rim = GOLD
	p.deck_a = STEEL_A
	p.deck_b = STEEL_B
	p.inner = p.band
	p.rail_color = ORANGE
	p.house_front = 5.8
	p.levels = 3
	p.level_h = 1.25
	p.trim = p.band
	p.cabin_front = 10.7
	p.cabin_back = 14.4
	p.cabin_half_width = 3.7
	p.cabin_h = 1.5
	p.helm_z = 8.6
	p.wings = PackedVector3Array([Vector3(0.0, 0.0, -3.2), Vector3(0.0, 0.0, -10.2)])
	p.wing_base = 3.0
	p.wing_height = 7.8
	p.wing_chord = 3.5
	p.wing_color = Color("ffba31")
	p.wing_band = WHITE
	p.wing_flap = p.hull
	p.lifeboats = true
	p.hazard = true
	p.crane_scale = 1.75
	p.rack_z = PackedFloat32Array([-8.0, -5.0, -2.0, 1.2])
	p.boom_mount_z = -11.5
	p.has_radar = true
	p.radar = Vector3(-2.6, p.cabin_top() + 0.08, 11.6)
	p.uplink = Vector3(2.6, p.cabin_top() + 2.2, 13.0)
	for s: float in [-1.0, 1.0]:
		p.crew_stations.append(Vector3(s * 4.05, p.deck_y, 0.0))
		for z: float in [-12.6, -6.6, -3.2]:
			p.pads.append(Vector3(s * 1.5, p.deck_y, z))
			p.pads.append(Vector3(s * 3.1, p.deck_y, z))
	_crew_deck(p)
	return p


## Tier 10: four swept wings straddle an open flight deck. A sun wheel
## turns between two gold-tipped fins above the bridge. Even the full
## drone fleet has its own pads, leaving the middle clear to walk through.
static func _horizon_plan() -> Plan:
	var p := Plan.new()
	p.half_length = 15.8
	p.half_width = 6.2
	p.freeboard = 1.55
	p.sheer = 1.0
	p.keel = 1.8
	p.deck_y = 0.82
	p.band = Color("38e0d6")
	p.stripe = GOLD
	p.hull = Color("502b89")
	p.boot = Color("211c49")
	p.bottom = p.boot
	p.rim = WHITE
	p.deck_a = Color("e8c48a")
	p.deck_b = Color("d9ad76")
	p.inner = p.hull
	p.rail_color = GOLD
	p.house_front = 6.2
	p.levels = 4
	p.level_h = 1.1
	p.trim = Color("382568")
	p.cabin_front = 11.1
	p.cabin_back = 15.3
	p.cabin_half_width = 4.2
	p.cabin_h = 1.6
	p.helm_z = 9.0
	p.wing_base = 3.4
	p.wing_height = 9.6
	p.wing_chord = 3.2
	p.wing_color = Color("8df6ed")
	p.wing_flap = Color("28a6b7")
	p.wing_band = GOLD
	p.crane_scale = 1.9
	p.rack_z = PackedFloat32Array([-8.2, -5.1, -2.0, 1.2])
	p.boom_mount_z = -12.2
	p.uplink = Vector3(0.0, p.cabin_top() + 1.7, 12.0)
	for z: float in [0.0, -6.6]:
		for s: float in [-1.0, 1.0]:
			p.crew_stations.append(Vector3(s * 4.65, p.deck_y, z))
	for s: float in [-1.0, 1.0]:
		p.wings.append(Vector3(s * 3.4, 0.0, -1.2))
		p.wings.append(Vector3(s * 3.4, 0.0, -8.4))
		for z: float in [-13.2, -11.5, -9.8, -8.1, -6.4, -4.7, -3.0, -1.3]:
			p.pads.append(Vector3(s * 1.45, p.deck_y, z))
	_crew_deck(p)
	return p


## Keep the same path from the helm to the Recycler and down the stairs
## when you change ship. The two pairs of cranes flank the flight deck.
static func _crew_deck(p: Plan) -> void:
	p.stations = _stations(p)
	p.center = Vector3(0.0, p.deck_y, 0.0)
	p.has_booms = true
	p.has_uplink = true
	p.recycler = Vector3(1.5, p.bridge_y(), p.house_front + 1.4)
	p.pile = Vector3(-1.5, p.bridge_y(), p.house_front + 1.3)
	p.pile_radius = 0.65
	for z: float in [3.8, -9.9]:
		var x: float = _deck_hw(p, z) - 0.95
		p.cranes.append(Vector3(x, p.deck_y, z))
		p.cranes.append(Vector3(-x, p.deck_y, z))


## The hull's cross-sections from the plan's sizes: a raked bow that sweeps
## up (or a blunt barge bow), a long straight middle, a flat transom.
static func _stations(p: Plan) -> Array[Vector4]:
	var l: float = p.half_length
	var w: float = p.half_width
	var f: float = p.freeboard
	var s: float = p.sheer
	var k: float = p.keel
	var bow0: float = 0.55 if p.blunt else 0.06
	var bow1: float = 0.84 if p.blunt else 0.52
	var stem: float = -0.15 * k if p.blunt else f * 0.55
	var out: Array[Vector4] = [
		Vector4(-l, w * bow0, f + s, stem),
		Vector4(-0.92 * l, w * bow1, f + 0.8 * s, -0.3 * k),
		Vector4(-0.75 * l, w * 0.88, f + 0.45 * s, -0.75 * k),
		Vector4(-0.45 * l, w * 0.99, f + 0.12 * s, -0.95 * k),
		Vector4(0.0, w, f, -k),
		Vector4(0.5 * l, w, f, -k),
		Vector4(0.85 * l, w * 0.98, f + 0.04, -0.85 * k),
		Vector4(l, w * 0.93, f + 0.08, -0.55 * k),
	]
	return out


# =============================================================================
# Hull and deck
# =============================================================================

## Half the walkable deck's width at z.
static func _deck_hw(p: Plan, z: float) -> float:
	return BoatModels._half_width_at(p.stations, z) * 0.93 - BoatModels.WALL


## What a thing at (x, z) stands on: the wheelhouse roof, the bridge deck or
## the working deck.
static func _on_top(p: Plan, x: float, z: float) -> float:
	if z >= p.cabin_front and z <= p.cabin_back and absf(x) <= p.cabin_half_width:
		return p.cabin_top()
	if z >= p.house_front:
		return p.bridge_y()
	return p.deck_y


## One cross-section, port gunwale round the keel to the starboard gunwale
## (13 points): gunwale band, sheer stripe, topsides, waterline band, bottom.
static func _ring(st: Vector4) -> PackedVector3Array:
	var hw: float = st.y
	var k: float = st.w
	var ys := PackedFloat32Array([st.z, st.z - 0.16, st.z - 0.3, 0.12, -0.12, lerpf(-0.12, k, 0.65), k])
	var xs := PackedFloat32Array([1.0, 1.0, 0.995, 0.97, 0.92, 0.66, 0.0])
	var out := PackedVector3Array()
	for i: int in 7:
		out.append(Vector3(-hw * xs[i], maxf(ys[i], k), st.x))
	for i: int in range(5, -1, -1):
		out.append(Vector3(hw * xs[i], maxf(ys[i], k), st.x))
	return out


static func _hull(kit: MeshKit, p: Plan) -> void:
	var colors: Array[Color] = [p.band, p.stripe, p.hull, p.boot, p.bottom, p.bottom]
	var rings: Array[PackedVector3Array] = []
	for st: Vector4 in p.stations:
		rings.append(_ring(st))
	kit.shininess = 0.3
	for i: int in rings.size() - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var mid_y: float = (p.stations[i].z + p.stations[i].w) * 0.5
		for j: int in 12:
			var a: Vector3 = r0[j]
			var b: Vector3 = r0[j + 1]
			var c: Vector3 = r1[j + 1]
			var d: Vector3 = r1[j]
			var centroid: Vector3 = (a + b + c + d) * 0.25
			kit.quad(a, b, c, d, colors[j if j < 6 else 11 - j], centroid - Vector3(0.0, mid_y, centroid.z))
	# The stem and the flat transom.
	var first: Vector4 = p.stations[0]
	var bow: PackedVector3Array = rings[0]
	var stern: PackedVector3Array = rings[rings.size() - 1]
	# Pair opposite points across the hull. This carries the paint stripes
	# right round the stern instead of pinching them into triangles.
	for j: int in 6:
		kit.quad(bow[j], bow[j + 1], bow[11 - j], bow[12 - j], colors[j], Vector3.FORWARD)
		kit.quad(stern[j], stern[j + 1], stern[11 - j], stern[12 - j], colors[j], Vector3.BACK)
	# Close the broad bow from inside, too, or the gap between the side
	# walls would show open sky from the working deck.
	if not p.crew_stations.is_empty():
		kit.box(Vector3(0.0, (first.z + p.deck_y) * 0.5, first.x + BoatModels.WALL * 0.6),
				Vector3(first.y * 2.0, first.z - p.deck_y, BoatModels.WALL), p.inner)
		kit.box(Vector3(0.0, first.z + BoatModels.RIM_H * 0.5, first.x + BoatModels.WALL * 0.5),
				Vector3(first.y * 2.0, BoatModels.RIM_H, BoatModels.WALL), p.rim)
	kit.shininess = 0.0
	# The gunwale cap along both sides.
	var rim_h: float = BoatModels.RIM_H
	var wall: float = BoatModels.WALL
	for i: int in p.stations.size() - 1:
		var s0: Vector4 = p.stations[i]
		var s1: Vector4 = p.stations[i + 1]
		for sgn: float in [-1.0, 1.0]:
			var o0 := Vector3(sgn * s0.y, s0.z + rim_h, s0.x)
			var o1 := Vector3(sgn * s1.y, s1.z + rim_h, s1.x)
			var in0 := Vector3(sgn * maxf(s0.y - wall, 0.0), s0.z + rim_h, s0.x)
			var in1 := Vector3(sgn * maxf(s1.y - wall, 0.0), s1.z + rim_h, s1.x)
			kit.quad(o0, o1, in1, in0, p.rim, Vector3.UP)
			kit.quad(Vector3(o0.x, s0.z, o0.z), Vector3(o1.x, s1.z, o1.z), o1, o0, p.rim, Vector3(sgn, 0.0, 0.0))


## Painted walkway lines on the working deck and a yellow edge at the house.
static func _deck_lines(kit: MeshKit, p: Plan) -> void:
	var z0: float = -p.half_length * 0.7
	var z1: float = p.stair_bottom() - 0.3
	var steps: int = 10
	for sgn: float in [-1.0, 1.0]:
		for i: int in steps:
			var za: float = lerpf(z0, z1, float(i) / float(steps))
			var zb: float = lerpf(z0, z1, float(i + 1) / float(steps))
			var xa: float = sgn * (_deck_hw(p, za) - 0.62)
			var xb: float = sgn * (_deck_hw(p, zb) - 0.62)
			var y: float = p.deck_y + 0.006
			kit.quad(Vector3(xa - 0.04, y, za), Vector3(xa + 0.04, y, za), Vector3(xb + 0.04, y, zb),
					Vector3(xb - 0.04, y, zb), GOLD, Vector3.UP)


# =============================================================================
# The deckhouse, the bridge deck, the stair, the wheelhouse, the helm
# =============================================================================

static func _house_width(p: Plan, z: float) -> float:
	return BoatModels._half_width_at(p.stations, z) - BoatModels.WALL * 0.5


## The house rises flush with the hull from the gunwale to the bridge deck;
## its front wall stands on the working deck. Window bands on every level.
static func _house(kit: MeshKit, p: Plan) -> void:
	var z0: float = p.house_front
	var z1: float = p.stern_z()
	var top: float = p.bridge_y()
	var wall: float = BoatModels.WALL
	var rim_h: float = BoatModels.RIM_H
	for i: int in HOUSE_SECTIONS:
		var za: float = lerpf(z0, z1, float(i) / float(HOUSE_SECTIONS))
		var zb: float = lerpf(z0, z1, float(i + 1) / float(HOUSE_SECTIONS))
		var wa: float = _house_width(p, za)
		var wb: float = _house_width(p, zb)
		var ga: float = BoatModels._gunwale_at(p.stations, za) + rim_h
		var gb: float = BoatModels._gunwale_at(p.stations, zb) + rim_h
		for s: float in [-1.0, 1.0]:
			kit.quad(Vector3(s * wa, ga, za), Vector3(s * wb, gb, zb), Vector3(s * wb, top, zb),
					Vector3(s * wa, top, za), p.house, Vector3(s, 0.0, 0.0))
			# A trim line at the top of each level.
			for lv: int in p.levels:
				var y: float = p.deck_y + float(lv + 1) * p.level_h
				kit.quad(Vector3(s * (wa + 0.012), y - 0.07, za), Vector3(s * (wb + 0.012), y - 0.07, zb),
						Vector3(s * (wb + 0.012), y, zb), Vector3(s * (wa + 0.012), y, za), p.trim, Vector3(s, 0.0, 0.0))
		# The bridge deck's planks.
		var da: float = wa - wall * 0.5
		var db: float = wb - wall * 0.5
		var strips: int = 10
		for k: int in strips:
			var f0: float = float(k) / float(strips)
			var f1: float = float(k + 1) / float(strips)
			kit.quad(Vector3(lerpf(-da, da, f0), top, za), Vector3(lerpf(-da, da, f1), top, za),
					Vector3(lerpf(-db, db, f1), top, zb), Vector3(lerpf(-db, db, f0), top, zb),
					p.deck_a if k % 2 == 0 else p.deck_b, Vector3.UP)
	# Front wall (from the working deck) and back wall (above the transom).
	var wf: float = BoatModels._half_width_at(p.stations, z0) - wall * 0.5
	kit.quad(Vector3(-wf, p.deck_y, z0), Vector3(wf, p.deck_y, z0), Vector3(wf, top, z0), Vector3(-wf, top, z0),
			p.house, Vector3.FORWARD)
	var ws: float = BoatModels._half_width_at(p.stations, z1) - wall * 0.5
	var gs: float = BoatModels._gunwale_at(p.stations, z1) + rim_h
	kit.quad(Vector3(-ws, gs, z1 + 0.004), Vector3(ws, gs, z1 + 0.004), Vector3(ws, top, z1 + 0.004),
			Vector3(-ws, top, z1 + 0.004), p.house, Vector3.BACK)
	# Trim lines across the front, and windows on every level.
	for lv: int in p.levels:
		var y_top: float = p.deck_y + float(lv + 1) * p.level_h
		kit.box(Vector3(0.0, y_top - 0.035, z0 - 0.012), Vector3(wf * 2.0, 0.07, 0.02), p.trim)
		var y_win: float = p.deck_y + (float(lv) + 0.5) * p.level_h
		var x: float = STAIR_HALF_WIDTH + 0.45
		while x < wf - 0.35:
			for s2: float in [-1.0, 1.0]:
				kit.box(Vector3(s2 * x, y_win, z0 - 0.012), Vector3(0.5, p.level_h * 0.36, 0.02), BoatModels.GLASS)
			x += 0.85
		var z: float = z0 + 0.55
		while z < z1 - 0.4:
			var hw: float = BoatModels._half_width_at(p.stations, z) - wall * 0.5
			if y_win - p.level_h * 0.2 > BoatModels._gunwale_at(p.stations, z) + 0.08:
				for s3: float in [-1.0, 1.0]:
					kit.box(Vector3(s3 * (hw + 0.012), y_win, z), Vector3(0.02, p.level_h * 0.36, 0.5), BoatModels.GLASS)
			z += 0.8
	# Life rings on the front wall corners.
	for s4: float in [-1.0, 1.0]:
		BoatModels._life_ring(kit, Vector3(s4 * (wf - 0.32), p.deck_y + 0.75, z0 - 0.04), Vector3.FORWARD, 0.2)


## One continuous line from the stair opening around to the stern centre.
## Both the mesh and the walking map mirror it for the port side.
static func _bridge_posts(p: Plan) -> PackedVector3Array:
	var y: float = p.bridge_y() + BRIDGE_RAIL_HEIGHT
	var z0: float = p.house_front + BRIDGE_RAIL_INSET
	var z1: float = p.stern_z() - BRIDGE_RAIL_INSET
	var spans: int = maxi(ceili((z1 - z0) / 0.9), 2)
	var posts := PackedVector3Array([Vector3(BRIDGE_OPENING, y, z0)])
	for i: int in spans + 1:
		var z: float = lerpf(z0, z1, float(i) / float(spans))
		posts.append(Vector3(BoatModels._half_width_at(p.stations, z) - BRIDGE_RAIL_SIDE, y, z))
	posts.append(Vector3(0.0, y, z1))
	return posts


static func _bridge_rail(kit: MeshKit, p: Plan) -> void:
	var posts: PackedVector3Array = _bridge_posts(p)
	var down: Vector3 = Vector3.DOWN * BRIDGE_RAIL_HEIGHT
	for s: float in [-1.0, 1.0]:
		var mirror := Vector3(s, 1.0, 1.0)
		for i: int in posts.size() - 1:
			var a: Vector3 = posts[i] * mirror
			var b: Vector3 = posts[i + 1] * mirror
			kit.bar(a + down, a, 0.03, p.rail_color)
			kit.bar(a, b, 0.035, p.rail_color)
			if i > 0 and i < posts.size() - 2:
				kit.bar(a + down * 0.5, b + down * 0.5, 0.025, p.rail_color)


## The stair from the working deck up the front of the house.
static func _stair(kit: MeshKit, p: Plan) -> void:
	var y0: float = p.deck_y
	var y1: float = p.bridge_y()
	var z0: float = p.stair_bottom()
	var z1: float = p.house_front
	var n: int = ceili((y1 - y0) / 0.24)
	var tread: float = (z1 - z0) / float(n)
	for k: int in n:
		var y: float = lerpf(y0, y1, float(k + 1) / float(n))
		var z: float = z0 + tread * (float(k) + 0.5)
		kit.box(Vector3(0.0, y - 0.04, z), Vector3(STAIR_HALF_WIDTH * 2.0, 0.08, tread + 0.03), p.deck_b)
		kit.box(Vector3(0.0, y - 0.006, z - tread * 0.5 + 0.03), Vector3(STAIR_HALF_WIDTH * 2.0, 0.014, 0.05), GOLD)
	for s: float in [-1.0, 1.0]:
		var x: float = s * STAIR_RAIL_X
		kit.bar(Vector3(x, y0, z0), Vector3(x, y1, z1), 0.08, p.trim)
		kit.bar(Vector3(x, y0 + STAIR_RAIL_HEIGHT, z0), Vector3(x, y1 + STAIR_RAIL_HEIGHT, z1), 0.04, p.rail_color)
		kit.bar(Vector3(x, y0, z0), Vector3(x, y0 + STAIR_RAIL_HEIGHT, z0), 0.035, p.rail_color)


## The wheelhouse at the back of the bridge deck: wrap-around windows, a
## sun visor, a door.
static func _cabin(kit: MeshKit, p: Plan) -> void:
	var y0: float = p.bridge_y()
	var h: float = p.cabin_h
	var zc: float = (p.cabin_front + p.cabin_back) * 0.5
	var length: float = p.cabin_back - p.cabin_front
	var w: float = p.cabin_half_width
	kit.box(Vector3(0.0, y0 + h * 0.5, zc), Vector3(w * 2.0, h, length), p.house)
	kit.box(Vector3(0.0, y0 + h + 0.04, zc - 0.12), Vector3(w * 2.0 + 0.2, 0.08, length + 0.4), p.trim)
	kit.box(Vector3(0.0, y0 + h * 0.62, p.cabin_front - 0.012), Vector3(w * 2.0 - 0.3, h * 0.42, 0.03), BoatModels.GLASS)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(s * (w + 0.012), y0 + h * 0.62, zc - length * 0.12), Vector3(0.03, h * 0.36, length * 0.55),
				BoatModels.GLASS)
		# Navigation lights on the visor corners: red to port, green to starboard.
		kit.ellipsoid(Vector3(s * (w + 0.06), y0 + h + 0.02, p.cabin_front + 0.15), Vector3(0.06, 0.06, 0.06), 3, 6,
				NAV_GREEN if s > 0.0 else NAV_RED)
	kit.box(Vector3(w * 0.55, y0 + h * 0.42, p.cabin_back + 0.012), Vector3(0.55, h * 0.84, 0.03), p.trim)
	BoatModels._porthole(kit, Vector3(w * 0.55, y0 + h * 0.62, p.cabin_back + 0.03), Vector3.BACK, 0.1)


## The helm console you steer from (the lever on top is a separate part).
static func _helm_console(kit: MeshKit, p: Plan) -> void:
	var h: Vector3 = p.helm()
	var tilt := Basis(Vector3.RIGHT, -0.4)
	kit.box(h + Vector3(0.0, 0.25, 0.05), Vector3(0.46, 0.5, 0.3), p.trim)
	kit.box(h + Vector3(0.0, 0.52, 0.06), Vector3(0.56, 0.06, 0.38), p.house, tilt)
	kit.box(h + Vector3(-0.15, 0.56, 0.1), Vector3(0.18, 0.012, 0.14), SCREEN, tilt)
	kit.box(h + Vector3(0.15, 0.56, 0.1), Vector3(0.18, 0.012, 0.14), BoatModels.GLASS, tilt)


## The helm lever, built around its pivot on the console: it swings left and
## right as you steer.
static func _helm_lever() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, 0.5, 0.0), Vector3.UP, 0.08, 0.08, 0.06, 8, BoatModels.DRUM_STEEL)
	kit.bar(Vector3(0.0, 0.56, 0.0), HELM_KNOB + Vector3(0.0, -0.03, 0.04), 0.045, BoatModels.TIN_DARK)
	kit.shininess = 0.7
	kit.ellipsoid(HELM_KNOB, Vector3(0.075, 0.075, 0.075), 3, 8, BoatModels.KNOB)
	kit.shininess = 0.0
	return kit.commit()


# =============================================================================
# Gear spots and deck props
# =============================================================================

## Paint, not a raised platform. The two white boot prints show where a
## deckhand will stand, facing out to sea. Drone pads have a yellow cross.
static func _crew_mark(kit: MeshKit, feet: Vector3, trim: Color) -> void:
	var side: float = signf(feet.x)
	kit.disc(feet + Vector3.UP * 0.009, Vector3.UP, 0.53, 8, GOLD)
	kit.disc(feet + Vector3.UP * 0.012, Vector3.UP, 0.46, 8, trim)
	for s: float in [-1.0, 1.0]:
		var at: Vector3 = feet + Vector3(0.0, 0.016, s * 0.13)
		kit.box(at + Vector3.RIGHT * side * 0.06, Vector3(0.25, 0.004, 0.15), WHITE)
		kit.box(at - Vector3.RIGHT * side * 0.13, Vector3(0.09, 0.004, 0.13), WHITE)


## The stern is the view you get when sailing with the chase camera.
## Wrap the windows round the back and give each ship its own transom badge.
static func _stern_gallery(kit: MeshKit, p: Plan) -> void:
	var z: float = p.stern_z() + 0.025
	var w: float = _house_width(p, p.stern_z())
	for level: int in range(1, p.levels):
		var y: float = p.deck_y + (float(level) + 0.5) * p.level_h
		kit.box(Vector3(0.0, y + 0.45 * p.level_h, z), Vector3(2.0 * w, 0.1, 0.04), p.trim)
		for s: float in [-1.0, 1.0]:
			var x: float = 1.4
			while x < w - 0.4:
				kit.box(Vector3(s * x, y, z), Vector3(0.66, 0.44, 0.06), BoatModels.GLASS)
				x += 0.86
	var c := Vector3(0.0, p.bridge_y() - p.level_h, z + 0.05)
	kit.disc(c, Vector3.BACK, 1.0, 16, p.trim)
	if p.blunt:
		BoatModels._life_ring(kit, c + Vector3.BACK * 0.08, Vector3.BACK, 0.65)
	else:
		kit.disc(c + Vector3.BACK * 0.02, Vector3.BACK, 0.6, 16, GOLD)
		for i: int in 3:
			kit.box(c + Vector3(0.0, -0.2 * i, 0.05), Vector3(1.75 - 0.22 * i, 0.11, 0.03), p.band)


## Sentinel: a lighthouse with a rotating double lens. Only the lens turns;
## the lookout balcony, cap and rubber fenders share the hull mesh.
static func _lightship(kit: MeshKit, p: Plan, parts: BoatModels.Parts) -> void:
	var foot := Vector3(0.0, p.cabin_top() + 0.08, (p.cabin_front + p.cabin_back) * 0.5)
	kit.lathe(foot, Vector3.UP, PackedVector2Array([Vector2(1.4, 0.0), Vector2(1.35, 0.3),
			Vector2(1.2, 0.3), Vector2(1.08, 1.3), Vector2(0.96, 2.3), Vector2(0.84, 3.3),
			Vector2(1.32, 3.6), Vector2(1.32, 3.8)]), 16,
			PackedColorArray([p.trim, GOLD, p.hull, WHITE, p.hull, WHITE, p.trim]))
	var gallery: Vector3 = foot + Vector3.UP * 3.8
	kit.torus(gallery + Vector3.UP * 0.48, Vector3.UP, 1.26, 0.04, 16, 4, GOLD)
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		var spoke := Vector3(cos(a), 0.0, sin(a))
		var post: Vector3 = gallery + spoke * 1.26
		kit.bar(post, post + Vector3.UP * 0.48, 0.045, p.trim)
		if i % 2 == 1:
			var pillar: Vector3 = gallery + spoke * 0.89
			kit.bar(pillar, pillar + Vector3.UP * 1.55, 0.09, p.trim)
	var roof: Vector3 = gallery + Vector3.UP * 1.55
	kit.frustum(roof, Vector3.UP, 0.65, 1.18, 0.15, 16, p.hull)
	kit.ellipsoid(roof + Vector3.UP * 0.72, Vector3.ONE * 0.17, 4, 8, GOLD)
	var lamp := MeshKit.new()
	lamp.shininess = 0.8
	lamp.frustum(Vector3.LEFT * 0.63, Vector3.RIGHT, 1.26, 0.52, 0.52, 12, p.trim, true, true, Color("fff9a4"))
	for s: float in [-1.0, 1.0]:
		lamp.torus(Vector3.RIGHT * s * 0.63, Vector3.RIGHT, 0.48, 0.065, 12, 4, GOLD)
		lamp.ellipsoid(Vector3.RIGHT * s * 0.63, Vector3(0.14, 0.34, 0.34), 4, 8, WHITE)
		for z: float in [-6.0, -2.5, 1.0, 4.5]:
			var x: float = s * (BoatModels._half_width_at(p.stations, z) + 0.15)
			var hub := Vector3(x, p.freeboard - 0.45, z)
			kit.bar(hub + Vector3(-s * 0.2, 0.55, 0.0), hub, 0.1, GOLD)
			kit.torus(hub, Vector3.RIGHT, 0.39, 0.16, 12, 5, INK)
	parts.add_spinner(lamp.commit(), gallery + Vector3.UP * 0.78, Vector3.UP, 0.18)


## Horizon: the blades of a giant ducted turbine form the rays of a sun.
## Its two swept supports and bronze rim stay still as the blades turn.
static func _sunrise(kit: MeshKit, p: Plan, parts: BoatModels.Parts) -> void:
	var foot := Vector3(0.0, p.cabin_top() + 0.08, p.cabin_back - 0.55)
	var hub: Vector3 = foot + Vector3.UP * 3.05
	kit.torus(hub, Vector3.BACK, 2.95, 0.2, 32, 6, p.trim)
	for s: float in [-1.0, 1.0]:
		kit.torus(hub + Vector3.BACK * (s * 0.16), Vector3.BACK, 2.95, 0.09, 32, 4, GOLD)
		var base: Vector3 = foot + Vector3.RIGHT * (s * 2.0)
		var tip: Vector3 = hub + Vector3(s * 4.2, 1.3, 0.0)
		kit.bar(base, tip, 0.42, p.hull)
		kit.bar(base.lerp(tip, 0.88), tip, 0.45, GOLD)
		kit.bar(hub + Vector3.RIGHT * s * 2.95, hub + Vector3.RIGHT * s * 3.6, 0.25, p.band)
		kit.bar(hub + Vector3.BACK * 0.34, base + Vector3.BACK * 0.34, 0.18, p.trim)
	var rotor := MeshKit.new()
	rotor.shininess = 0.65
	rotor.ellipsoid(Vector3.ZERO, Vector3(0.88, 0.88, 0.43), 8, 16, ORANGE)
	rotor.torus(Vector3.ZERO, Vector3.BACK, 0.88, 0.11, 16, 5, GOLD)
	for i: int in 12:
		var angle: float = TAU * float(i) / 12.0
		var axis := Vector3(cos(angle), sin(angle), 0.0)
		var tangent := Vector3(-axis.y, axis.x, 0.0)
		var a: Vector3 = axis * 0.8 + tangent * 0.18
		var b: Vector3 = axis * 2.5 + tangent * 0.72
		var c: Vector3 = axis * 2.61 + tangent * 0.12
		var d: Vector3 = axis * 0.8 - tangent * 0.18
		rotor.quad(a, b, c, d, GOLD if i % 2 == 0 else ORANGE, Vector3.FORWARD)
		rotor.quad(a, b, c, d, GOLD if i % 2 == 0 else ORANGE, Vector3.BACK)
	parts.add_spinner(rotor.commit(), hub, Vector3.BACK, 0.12)


## Drone pads, crane plates, the Recycler's plinth and the trash hatch.
static func _gear_spots(kit: MeshKit, p: Plan) -> void:
	for pad: Vector3 in p.pads:
		BoatModels._drone_pad(kit, pad, PAD_RADIUS)
	for c: Vector3 in p.cranes:
		kit.disc(c + Vector3(0.0, 0.006, 0.0), Vector3.UP, 0.37 * p.crane_scale, 12, BoatModels.PLATE)
		for i: int in 6:
			var a: float = TAU * float(i) / 6.0
			kit.box(c + Vector3(cos(a), 0.0, sin(a)) * 0.3 * p.crane_scale + Vector3(0.0, 0.018, 0.0),
					Vector3(0.05, 0.025, 0.05), BoatModels.PLATE_BOLT)
	kit.disc(p.recycler + Vector3(0.0, 0.006, 0.0), Vector3.UP, 0.62, 16, p.rim)
	kit.box(p.pile + Vector3(0.0, 0.02, 0.0), Vector3(p.pile_radius * 2.3, 0.04, p.pile_radius * 2.1), INK)
	kit.box(p.pile + Vector3(0.0, 0.045, 0.0), Vector3(p.pile_radius * 2.1, 0.012, p.pile_radius * 1.9), BoatModels.HATCH)


## Bollards and anchors at the bow.
static func _bow_gear(kit: MeshKit, p: Plan) -> void:
	var z: float = -p.half_length * 0.72
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (_deck_hw(p, z) - 0.35), p.deck_y, z)
		kit.frustum(at, Vector3.UP, 0.24, 0.11, 0.09, 8, INK)
		kit.frustum(at + Vector3(0.0, 0.24, 0.0), Vector3.UP, 0.05, 0.13, 0.13, 8, INK)
		# The anchor sits in a pocket on the bow, out of the way.
		var az: float = -p.half_length * 0.86
		var hw: float = BoatModels._half_width_at(p.stations, az)
		var ay: float = BoatModels._gunwale_at(p.stations, az) - 0.35
		kit.box(Vector3(s * (hw + 0.01), ay, az), Vector3(0.04, 0.42, 0.5), INK,
				Basis(Vector3.UP, s * 0.5))
		kit.box(Vector3(s * (hw + 0.035), ay - 0.05, az), Vector3(0.04, 0.3, 0.12), BoatModels.DRUM_STEEL,
				Basis(Vector3.UP, s * 0.5))


## A wing sail's mast: a tall white pole with a slewing ring and a gold cap.
static func _wing_mast(kit: MeshKit, p: Plan) -> void:
	var y0: float = p.deck_y
	var top: float = y0 + p.wing_base + p.wing_height + 0.3
	kit.box(Vector3.UP * (y0 + 0.06), Vector3(0.36, 0.12, 0.36), BoatModels.PLATE)
	kit.frustum(Vector3.UP * y0, Vector3.UP, top - y0, 0.11, 0.08, 8, WHITE)
	kit.torus(Vector3.UP * (y0 + p.wing_base - 0.05), Vector3.UP, 0.14, 0.04, 10, 3, p.trim)
	kit.shininess = 0.8
	kit.frustum(Vector3.UP * top, Vector3.UP, 0.14, 0.11, 0.0, 8, GOLD)
	kit.shininess = 0.0


## A rigid wing sail, built around its mast (pointing back, +Z): a thick
## aerofoil from `wing_base` up, tapering toward the top, with a lighter flap
## at the back and two colored bands. Turned by the wind like a boom.
static func _wing(p: Plan) -> ArrayMesh:
	var kit := MeshKit.new()
	var chord_t := PackedFloat32Array([0.0, 0.04, 0.12, 0.25, 0.4, 0.55, 0.7, 0.72, 0.85, 1.0])
	var heights := PackedFloat32Array([0.0, 0.2, 0.26, 0.64, 0.7, 1.0])
	var y0: float = p.deck_y + p.wing_base
	kit.shininess = 0.35
	for j: int in heights.size() - 1:
		var band: bool = j == 1 or j == 3
		var sec0: PackedVector3Array = _wing_section(p, chord_t, y0, heights[j])
		var sec1: PackedVector3Array = _wing_section(p, chord_t, y0, heights[j + 1])
		var n: int = chord_t.size()
		for i: int in n - 1:
			var col: Color = p.wing_band if band else (p.wing_flap if chord_t[i] >= 0.72 else p.wing_color)
			for s: int in 2:
				# sec holds the starboard surface (0..n-1) then port (n..2n-1).
				var o: int = s * n
				var facing := Vector3(1.0 if s == 0 else -1.0, 0.0, 0.0)
				kit.quad(sec0[o + i], sec0[o + i + 1], sec1[o + i + 1], sec1[o + i], col, facing)
	# Caps top and bottom.
	for cap: int in 2:
		var sec: PackedVector3Array = _wing_section(p, chord_t, y0, float(cap))
		var n2: int = chord_t.size()
		var mid: Vector3 = (sec[0] + sec[n2 - 1]) * 0.5
		for i2: int in n2 - 1:
			var up := Vector3.UP if cap == 1 else Vector3.DOWN
			kit.tri(mid, sec[i2], sec[i2 + 1], p.trim, up)
			kit.tri(mid, sec[n2 + i2], sec[n2 + i2 + 1], p.trim, up)
	kit.shininess = 0.0
	return kit.commit()


## One horizontal slice of the wing at height share `u` (0 = bottom, 1 = top).
static func _wing_section(p: Plan, chord_t: PackedFloat32Array, y0: float, u: float) -> PackedVector3Array:
	var chord: float = p.wing_chord * lerpf(1.0, 0.62, u)
	var lead: float = -0.25 * chord + p.wing_chord * 0.12 * u
	var y: float = y0 + p.wing_height * u
	var out := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		for t: float in chord_t:
			# A classic symmetric aerofoil, 15% thick.
			var half: float = 0.75 * (0.2969 * sqrt(t) - 0.126 * t - 0.3516 * t * t + 0.2843 * t * t * t
					- 0.1036 * t * t * t * t) * chord
			out.append(Vector3(side * maxf(half, 0.004), y, lead + t * chord))
	return out


## A glass greenhouse dome full of round toon trees, on a colored base ring.
static func _dome(kit: MeshKit, c: Vector3, r: float, ring: Color) -> void:
	kit.frustum(c, Vector3.UP, 0.35, r + 0.1, r + 0.05, 20, ring)
	var base: Vector3 = c + Vector3(0.0, 0.35, 0.0)
	kit.disc(base + Vector3(0.0, 0.02, 0.0), Vector3.UP, r - 0.05, 20, SOIL)
	var trees: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.48, 0.0, 0.26), Vector3(-0.44, 0.0, 0.35),
			Vector3(0.35, 0.0, -0.44), Vector3(-0.48, 0.0, -0.3), Vector3(0.09, 0.0, 0.65)]
	for i: int in trees.size():
		var t: Vector3 = base + trees[i] * r
		var tall: float = (1.0 + 0.35 * float(i % 3) - (0.35 if i > 0 else -0.3)) * r / 2.3
		kit.frustum(t, Vector3.UP, tall * 0.6, 0.09, 0.07, 6, TRUNK)
		kit.ellipsoid(t + Vector3(0.0, tall * 0.6 + 0.35, 0.0), Vector3(0.45, 0.42, 0.45) * (0.8 + 0.1 * float(i % 3)) * r / 2.3,
				4, 8, LEAF if i % 2 == 0 else LEAF_DARK, Basis.IDENTITY, 0.12, i + 1)
	var ribs: int = 12
	var rings: int = 5
	for k: int in ribs:
		var a: float = TAU * float(k) / float(ribs)
		var prev: Vector3 = base + Vector3(cos(a), 0.0, sin(a)) * r
		for j: int in rings:
			var phi: float = PI * 0.5 * float(j + 1) / float(rings)
			var q: Vector3 = base + Vector3(cos(a) * cos(phi) * r, sin(phi) * r * 0.85, sin(a) * cos(phi) * r)
			kit.bar(prev, q, 0.05, DOME_FRAME)
			prev = q
	for j2: int in rings - 1:
		var phi2: float = PI * 0.5 * float(j2 + 1) / float(rings)
		kit.torus(base + Vector3(0.0, sin(phi2) * r * 0.85, 0.0), Vector3.UP, cos(phi2) * r, 0.03, 24, 3, DOME_FRAME)
	kit.shininess = 0.9
	kit.frustum(base, Vector3.UP, sin(PI * 0.1) * r * 0.85, r, cos(PI * 0.1) * r, 24, DOME_GLASS, false, false)
	kit.shininess = 0.0
	kit.ellipsoid(base + Vector3(0.0, r * 0.85, 0.0), Vector3(0.14, 0.1, 0.14), 3, 8, GOLD)


## A raked oval funnel with a colored band and a black top.
static func _funnel(kit: MeshKit, base: Vector3, height: float, body: Color, band: Color) -> void:
	kit.xform = Transform3D(Basis(Vector3.RIGHT, 0.16) * Basis.from_scale(Vector3(1.0, 1.0, 1.45)), base)
	kit.frustum(Vector3.ZERO, Vector3.UP, height, 0.42, 0.37, 12, body)
	kit.frustum(Vector3(0.0, height * 0.55, 0.0), Vector3.UP, height * 0.2, 0.405, 0.395, 12, band, false, false)
	kit.frustum(Vector3(0.0, height, 0.0), Vector3.UP, 0.14, 0.375, 0.36, 12, INK)
	kit.disc(Vector3(0.0, height + 0.12, 0.0), Vector3.UP, 0.3, 12, INK)
	# A green leaf on the band: clean fuel.
	kit.ellipsoid(Vector3(0.405, height * 0.65, 0.0), Vector3(0.02, 0.12, 0.2), 3, 6, LEAF, Basis(Vector3.RIGHT, 0.6))
	kit.ellipsoid(Vector3(-0.405, height * 0.65, 0.0), Vector3(0.02, 0.12, 0.2), 3, 6, LEAF, Basis(Vector3.RIGHT, 0.6))
	kit.xform = Transform3D.IDENTITY


## A shipping container of cleanup gear (1 m wide, 1 m tall) with ribs.
static func _container(kit: MeshKit, at: Vector3, length: float, color: Color) -> void:
	kit.box(at + Vector3(0.0, 0.5, 0.0), Vector3(1.0, 1.0, length), color)
	var ribs: int = maxi(int(length / 0.35), 2)
	for i: int in ribs:
		var z: float = lerpf(-length * 0.5 + 0.15, length * 0.5 - 0.15, float(i) / float(ribs - 1))
		kit.box(at + Vector3(0.0, 0.5, z), Vector3(1.03, 0.92, 0.05), color.darkened(0.18))
	kit.box(at + Vector3(0.0, 1.01, 0.0), Vector3(1.04, 0.03, length + 0.04), color.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		kit.box(at + Vector3(0.0, 0.5, s * (length * 0.5 + 0.012)), Vector3(0.7, 0.8, 0.02), color.lightened(0.15))


## Two orange enclosed lifeboats hanging on davits at the house sides.
static func _lifeboats(kit: MeshKit, p: Plan) -> void:
	var z: float = lerpf(p.house_front, p.stern_z(), 0.55)
	var y: float = p.bridge_y() - p.level_h * 0.45
	for s: float in [-1.0, 1.0]:
		var hw: float = BoatModels._half_width_at(p.stations, z)
		var c := Vector3(s * (hw + 0.42), y, z)
		kit.ellipsoid(c, Vector3(0.38, 0.34, 1.15), 5, 10, ORANGE)
		kit.ellipsoid(c + Vector3(0.0, 0.2, 0.0), Vector3(0.3, 0.2, 0.95), 4, 10, WHITE)
		kit.box(c + Vector3(s * 0.33, 0.05, 0.0), Vector3(0.02, 0.1, 1.2), INK)
		for dz: float in [-0.75, 0.75]:
			kit.bar(Vector3(s * (hw - 0.05), p.bridge_y(), z + dz), Vector3(s * (hw + 0.42), y + 0.5, z + dz), 0.06,
					BoatModels.DRUM_STEEL)
			kit.bar(Vector3(s * (hw + 0.42), y + 0.5, z + dz), c + Vector3(0.0, 0.3, dz * 0.8), 0.015, INK)


## A big green leaf painted on each side of the bow.
static func _leaf_logos(kit: MeshKit, p: Plan) -> void:
	var z: float = -p.half_length * 0.6
	var y: float = BoatModels._gunwale_at(p.stations, z) * 0.55
	var size: float = clampf(p.half_length * 0.07, 0.35, 0.8)
	for s: float in [-1.0, 1.0]:
		var hw: float = BoatModels._half_width_at(p.stations, z)
		var at := Vector3(s * (hw + 0.006), y, z)
		var lean := Basis(Vector3.RIGHT, -0.55)
		kit.ellipsoid(at, Vector3(0.012, size * 0.55, size), 3, 10, LEAF, lean)
		kit.box(at + Vector3(s * 0.006, 0.0, 0.0), Vector3(0.012, 0.03, size * 1.7), LEAF_DARK, lean)


## Yellow and black hazard stripes along the bottom of the house front.
static func _hazard_band(kit: MeshKit, p: Plan) -> void:
	var z: float = p.house_front - 0.014
	var wf: float = BoatModels._half_width_at(p.stations, p.house_front) - BoatModels.WALL
	kit.box(Vector3(0.0, p.deck_y + 0.13, z), Vector3(wf * 2.0, 0.26, 0.02), GOLD)
	var x: float = -wf + 0.15
	while x < wf - 0.1:
		if absf(x) > STAIR_HALF_WIDTH + 0.1:
			kit.box(Vector3(x, p.deck_y + 0.13, z - 0.004), Vector3(0.1, 0.28, 0.006), INK, Basis(Vector3.BACK, 0.6))
		x += 0.32


## A white wind turbine tower from whatever it stands on up to the hub.
static func _turbine_tower(kit: MeshKit, p: Plan, hub: Vector3) -> void:
	var foot: float = _on_top(p, hub.x, hub.z)
	kit.frustum(Vector3(hub.x, foot, hub.z), Vector3.UP, hub.y - foot, 0.16, 0.09, 8, WHITE)
	kit.ellipsoid(hub + Vector3(0.0, 0.0, -0.05), Vector3(0.2, 0.2, 0.45), 4, 8, WHITE)


## The laser uplink's tower (the dish on top is a spinner).
static func _uplink_tower(kit: MeshKit, p: Plan) -> void:
	var foot: float = _on_top(p, p.uplink.x, p.uplink.z)
	kit.frustum(Vector3(p.uplink.x, foot, p.uplink.z), Vector3.UP, p.uplink.y - foot, 0.3, 0.16, 8, p.trim)
	kit.torus(Vector3(p.uplink.x, foot + (p.uplink.y - foot) * 0.5, p.uplink.z), Vector3.UP, 0.25, 0.04, 10, 3, GOLD)


## A short radar mast with a horn and a masthead light (the radar bar spins).
static func _radar_mast(kit: MeshKit, p: Plan) -> void:
	var at: Vector3 = p.radar
	kit.frustum(at, Vector3.UP, 0.62, 0.09, 0.06, 8, WHITE)
	kit.box(at + Vector3(0.0, 0.42, 0.0), Vector3(0.5, 0.04, 0.3), p.trim)
	kit.shininess = 0.85
	kit.frustum(at + Vector3(0.18, 0.46, 0.0), Vector3.FORWARD, 0.22, 0.03, 0.08, 8, BoatModels.KNOB)
	kit.shininess = 0.0
	kit.ellipsoid(at + Vector3(-0.18, 0.5, 0.0), Vector3(0.05, 0.05, 0.05), 3, 6, Color.WHITE)


# =============================================================================
# Moving parts
# =============================================================================

## A radar bar on a little post (spins).
static func _radar(trim: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3.ZERO, Vector3.UP, 0.12, 0.05, 0.04, 6, BoatModels.DRUM_STEEL)
	kit.box(Vector3(0.0, 0.17, 0.0), Vector3(0.9, 0.1, 0.1), WHITE)
	kit.box(Vector3(0.0, 0.17, -0.055), Vector3(0.86, 0.06, 0.01), trim)
	return kit.commit()


## Three white blades round a gold hub (turns around Z).
static func _turbine_rotor() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.8
	kit.ellipsoid(Vector3.ZERO, Vector3(0.16, 0.16, 0.22), 4, 8, GOLD)
	kit.shininess = 0.2
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var dir := Vector3(cos(a), sin(a), 0.0)
		var side := Vector3(-sin(a), cos(a), 0.0)
		kit.quad(dir * 0.1 + side * 0.1, dir * 1.6 + side * 0.045, dir * 1.6 - side * 0.035, dir * 0.1 - side * 0.08,
				WHITE, Vector3.FORWARD)
		kit.quad(dir * 0.1 - side * 0.08, dir * 1.6 - side * 0.035, dir * 1.6 + side * 0.045, dir * 0.1 + side * 0.1,
				WHITE, Vector3.BACK)
		kit.box(dir * 1.48, Vector3(0.12, 0.12, 0.03), NAV_RED, Basis(Vector3.BACK, a))
	return kit.commit()


## The big uplink dish that talks to the laser satellite (turns slowly).
static func _uplink_dish(trim: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(50.0))
	kit.shininess = 0.5
	# Out along the back of the bowl, round the rim and back in along the
	# inside: a bowl with a thickness, solid from both sides.
	var profile := PackedVector2Array([Vector2(0.05, 0.0), Vector2(0.55, 0.12), Vector2(0.95, 0.34), Vector2(1.05, 0.42),
			Vector2(0.98, 0.45), Vector2(0.52, 0.2), Vector2(0.05, 0.1)])
	kit.xform = Transform3D(tilt, Vector3(0.0, 0.25, 0.0))
	kit.lathe(Vector3.ZERO, Vector3.UP, profile, 18, PackedColorArray([WHITE, WHITE, trim, trim, DOME_FRAME, DOME_FRAME]))
	kit.bar(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.9, 0.0), 0.04, GOLD)
	kit.ellipsoid(Vector3(0.0, 0.92, 0.0), Vector3(0.08, 0.08, 0.08), 3, 6, NAV_RED)
	kit.xform = Transform3D.IDENTITY
	kit.frustum(Vector3(0.0, -0.1, 0.0), Vector3.UP, 0.35, 0.14, 0.1, 8, trim.darkened(0.3))
	return kit.commit()
