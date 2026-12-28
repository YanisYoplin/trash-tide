extends RefCounted
## Fleet miniatures. Reuse the original hull lines and paint, but bake the sails,
## cabin and oversized tools into the SAME mesh. No full-sized player gear or deck.
## All dimensions here are artwork in metres; the bow faces -Z.

const FleetLog = preload("res://scripts/systems/FleetLog.gd")
const Ship = FleetLog.Ship
const WHITE := ShipModels.WHITE
const GOLD := BoatModels.TRAWLER_YELLOW
const INK := ShipModels.INK
const DECK: float = 0.28
# Keep plenty of freeboard even on the smaller versions of the big ships.
const HULL_SCALE: Array[Vector3] = [Vector3(1.0, 1.2, 1.0), Vector3(0.94, 1.15, 0.88),
		Vector3(0.84, 1.1, 0.75), Vector3(0.62, 0.84, 0.53), Vector3(0.49, 0.74, 0.47), Vector3(0.46, 0.78, 0.42)]


class Model:
	extends RefCounted
	var hull: ArrayMesh
	var masthead: Vector3
	var bow: float
	var stern: float
	var half_beam: float


static func build(i: int, paint: Color) -> Model:
	var model := Model.new()
	var kit := MeshKit.new()
	var size: Vector3 = HULL_SCALE[i]
	kit.xform = Transform3D(Basis.from_scale(size), Vector3.ZERO)
	var stations: Array[Vector4] = []
	if i >= Ship.BARGE:
		var plan: ShipModels.Plan = ShipModels.plan(FleetLog.IDS[i])
		stations = plan.stations
		ShipModels._hull(kit, plan)
		BoatModels._interior(kit, stations, DECK / size.y, 4, plan.inner, plan.deck_a, plan.deck_b)
	else:
		match i:
			Ship.DINGHY:
				stations = BoatModels.DINGHY_STATIONS
				BoatModels._dinghy_hull(kit)
			Ship.SKIFF:
				stations = BoatModels.SKIFF_STATIONS
				BoatModels._hull(kit, stations, BoatModels._skiff_paint, BoatModels.DECK_A)
			Ship.TRAWLER:
				stations = BoatModels.TRAWLER_STATIONS
				BoatModels._hull(kit, stations, BoatModels._trawler_paint, GOLD)
		BoatModels._interior(kit, stations, DECK / size.y, 4, BoatModels.INTERIOR, BoatModels.DECK_A, BoatModels.SEAT)
	kit.xform = Transform3D.IDENTITY
	model.bow = stations[0].x * size.z
	model.stern = stations[-1].x * size.z
	model.half_beam = BoatModels._half_width_at(stations, 0.0) * size.x
	# Close the inside of the stem, particularly the barge's wide, flat nose.
	var nose: float = (stations[0].z + BoatModels.RIM_H) * size.y
	kit.box(Vector3(0.0, (DECK + nose) * 0.5, model.bow + 0.04),
			Vector3(stations[0].y * size.x * 2.0, nose - DECK, 0.06), paint)

	match i:
		Ship.DINGHY:
			model.masthead = _sail(kit, i, -0.85, 1.05, 3.1, 1.48, paint)
			_dinghy(kit, paint)
		Ship.SKIFF:
			model.masthead = _sail(kit, i, -1.08, 1.28, 3.65, 1.95, paint)
			_skiff(kit, paint)
		Ship.TRAWLER:
			model.masthead = _sail(kit, i, -0.85, 1.85, 4.25, 1.78, paint)
			_trawler(kit, paint)
		Ship.BARGE:
			model.masthead = _sail(kit, i, -0.68, 1.18, 3.95, 1.5, paint)
			_barge(kit, paint)
		Ship.CLIPPER:
			model.masthead = _sail(kit, i, -0.32, 1.1, 5.0, 1.75, paint)
			_sail(kit, i, -2.05, 1.1, 4.15, 1.44, paint, false)
			_cabin(kit, Vector3(0.0, DECK, 2.2), Vector3(1.94, 1.23, 1.55), BoatModels.TRAWLER_GREEN)
			_sweepers(kit, paint)
		Ship.MOTHERSHIP:
			model.masthead = _sail(kit, i, 0.0, 1.5, 5.12, 1.58, paint)
			_sail(kit, i, -2.9, 1.5, 4.4, 1.25, paint, false)
			_mothership(kit, paint)
	_pennant(kit, model.masthead, paint)
	model.hull = kit.commit()
	return model


## The old boats carry triangular canvas, the newer ones broad wing sails.
## Cant the sails across the deck so you can still read them from astern.
static func _sail(kit: MeshKit, i: int, z: float, foot: float, top: float, chord: float,
		paint: Color, main: bool = true) -> Vector3:
	var wing: bool = i >= Ship.BARGE
	var mast: Color = WHITE if wing else BoatModels.WOOD_DARK
	var peak := Vector3(0.0, top, z)
	var span := Vector3(0.6 if main else -0.6, 0.0, 0.8) * chord
	var base := Vector3(0.0, foot, z)
	var drop: float = 0.7 if main else 0.0
	kit.bar(Vector3(0.0, DECK, z), peak, 0.115, mast)
	kit.bar(base, base + span, 0.09, mast)
	var point := func(s: float, t: float) -> Vector3:
		var taper: float = 1.0 - t * (0.42 if wing else 1.0)
		return base + Vector3.UP * (top - drop - foot) * t + span * s * taper \
				+ Vector3.RIGHT * (0.19 * sin(s * PI) * taper)
	var stripe := func(s: float, t: float) -> Color:
		if i == Ship.DINGHY:
			if s < 0.3 and t > 0.5 and t < 0.75:
				return BoatModels.SAIL_PATCH_BLUE
			if s > 0.49 and t > 0.15 and t < 0.4:
				return paint
		elif i == Ship.TRAWLER:
			return BoatModels.TANBARK if t > 0.15 else BoatModels.SAIL
		elif t < 0.15 or (t > 0.5 and t < 0.75):
			return paint
		elif i == Ship.SKIFF and t > 0.85:
			return BoatModels.SKIFF_BLUE
		elif wing and s > 0.75:
			return paint.darkened(0.3)
		return BoatModels.SAIL
	var flex := func(s: float, t: float) -> Vector2:
		return Vector2.ZERO if wing else Vector2(0.0, s * sin(t * PI) * 0.55)
	kit.cloth(point, stripe, flex, 4, 8, Vector3.RIGHT)
	return peak


## Forked racing colours matching the map. Only the loose end flutters.
static func _pennant(kit: MeshKit, peak: Vector3, paint: Color) -> void:
	var point := func(s: float, t: float) -> Vector3:
		var notch: float = 1.0 - 0.26 * (1.0 - absf(t * 2.0 - 1.0)) * s
		return peak + Vector3(-0.64 * s, -0.62 * t, 1.46 * notch * s)
	var stripe := func(s: float, _t: float) -> Color: return INK if s < 0.15 else paint
	var flutter := func(s: float, _t: float) -> Vector2: return Vector2(0.0, s)
	kit.cloth(point, stripe, flutter, 7, 2, Vector3.RIGHT)


static func _dinghy(kit: MeshKit, paint: Color) -> void:
	# The original tin bucket, now doing duty as a tiny hopper between two oars.
	kit.box(Vector3(0.0, 0.47, 0.82), Vector3(1.4, 0.1, 0.54), BoatModels.SEAT)
	kit.frustum(Vector3(0.0, 0.52, 0.82), Vector3.UP, 0.45, 0.23, 0.34, 8, BoatModels.TIN, false, true, INK)
	kit.torus(Vector3(0.0, 0.97, 0.82), Vector3.UP, 0.34, 0.055, 8, 3, paint)
	for side: float in [-1.0, 1.0]:
		var handle := Vector3(side * 0.23, 0.7, -0.32)
		var blade := Vector3(side * 1.5, 0.1, 0.66)
		kit.bar(handle, blade, 0.085, BoatModels.WOOD_DARK)
		kit.box(blade, Vector3(0.27, 0.11, 0.61), paint, Basis.looking_at(handle - blade))


static func _skiff(kit: MeshKit, paint: Color) -> void:
	kit.box(Vector3(0.0, 0.56, 1.3), Vector3(1.25, 0.56, 0.8), WHITE)
	kit.box(Vector3(0.0, 0.89, 1.3), Vector3(1.33, 0.12, 0.86), BoatModels.SKIFF_BLUE)
	BoatModels._life_ring(kit, Vector3(0.0, 0.73, 1.76), Vector3.BACK, 0.24)
	# Twin scoop nets rake the water on either side of the bow.
	for side: float in [-1.0, 1.0]:
		var rim := Vector3(side * 1.34, 0.29, -1.43)
		kit.bar(Vector3(side * 0.48, 0.9, 0.35), rim + Vector3.UP * 0.48, 0.09, BoatModels.WOOD_DARK)
		kit.bar(Vector3(side * 0.6, DECK, 0.1), Vector3(side * 0.6, 0.9, 0.1), 0.12, GOLD)
		kit.torus(rim, Vector3.FORWARD, 0.5, 0.082, 10, 4, paint)
		for n: int in 6:
			var a: float = TAU * float(n) / 6.0
			kit.bar(rim + Vector3(cos(a), sin(a), 0.0) * 0.5, rim + Vector3.BACK * 0.72, 0.045, WHITE)


static func _cabin(kit: MeshKit, base: Vector3, size: Vector3, trim: Color) -> void:
	kit.box(base + Vector3.UP * size.y * 0.5, size, WHITE)
	kit.box(base + Vector3.UP * size.y * 0.69, Vector3(size.x + 0.035, 0.36, size.z + 0.035), BoatModels.GLASS)
	kit.box(base + Vector3.UP * size.y, Vector3(size.x + 0.19, 0.14, size.z + 0.18), trim)
	for side: float in [-1.0, 1.0]:
		kit.box(base + Vector3(side * size.x * 0.21, size.y * 0.69, 0.0), Vector3(0.09, 0.39, size.z + 0.06), WHITE)


static func _trawler(kit: MeshKit, paint: Color) -> void:
	_cabin(kit, Vector3(0.0, DECK, -1.3), Vector3(1.38, 1.22, 1.06), BoatModels.ROOF_RED)
	kit.frustum(Vector3(-0.36, 1.5, -1.45), Vector3.UP, 0.58, 0.19, 0.16, 8, GOLD, false, true, INK)
	# Big hooked claw over the transom, with a black cable inside the jib.
	var elbow := Vector3(0.0, 2.04, 1.25)
	var tip := Vector3(0.0, 2.54, 2.92)
	kit.bar(Vector3(0.0, DECK, 1.25), elbow, 0.42, paint)
	kit.bar(elbow, tip, 0.25, GOLD)
	kit.bar(elbow - Vector3.UP * 0.64, elbow.lerp(tip, 0.68), 0.1, INK)
	var claw := Vector3(0.0, 1.28, tip.z)
	kit.bar(tip, claw, 0.065, INK)
	kit.box(claw, Vector3(0.44, 0.29, 0.38), paint)
	for side: float in [-1.0, 1.0]:
		var joint: Vector3 = claw + Vector3(side * 0.43, -0.36, 0.0)
		kit.bar(claw, joint, 0.17, GOLD)
		kit.bar(joint, claw + Vector3(side * 0.18, -0.72, 0.0), 0.15, INK)


static func _barge(kit: MeshKit, paint: Color) -> void:
	_cabin(kit, Vector3(0.0, DECK, 1.89), Vector3(2.56, 1.44, 1.5), paint)
	# A blunt, wide striped intake roller with two chunky lifting arms.
	kit.frustum(Vector3(-1.8, 0.4, -3.24), Vector3.RIGHT, 3.6, 0.43, 0.43, 10, GOLD, true, true, INK)
	for side: float in [-1.0, 1.0]:
		kit.bar(Vector3(side * 1.4, 0.93, -1.25), Vector3(side * 1.68, 0.4, -3.24), 0.25, paint)
		for n: int in 3:
			var band := Vector3(side * (0.18 + n * 0.5), 0.4, -3.24)
			kit.frustum(band, Vector3.RIGHT * side, 0.21, 0.45, 0.45, 10, INK, false, false)


static func _sweepers(kit: MeshKit, paint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var tip := Vector3(side * 2.62, 0.22, -3.63)
		var root := Vector3(side * 1.03, 0.75, -1.94)
		kit.bar(root, tip, 0.2, GOLD)
		kit.bar(root.lerp(tip, 0.25), tip, 0.28, paint)
		kit.ellipsoid(tip, Vector3(0.24, 0.27, 0.45), 4, 8, ShipModels.ORANGE)


static func _mothership(kit: MeshKit, paint: Color) -> void:
	var teal := Color("2fb5a8")
	_cabin(kit, Vector3(0.0, DECK, 2.48), Vector3(2.75, 1.36, 2.55), teal)
	_cabin(kit, Vector3(0.0, 1.7, 2.78), Vector3(2.05, 0.98, 1.33), paint)
	var dome := Vector3(0.0, 0.67, -1.55)
	kit.frustum(Vector3(0.0, DECK, dome.z), Vector3.UP, 0.39, 1.05, 1.08, 12, teal)
	kit.shininess = 0.72
	kit.ellipsoid(dome, Vector3(1.0, 0.88, 1.0), 6, 12, ShipModels.DOME_GLASS)
	kit.torus(dome + Vector3.UP * 0.44, Vector3.UP, 0.87, 0.04, 12, 3, WHITE)
	# The Mothership's pink-tipped orbital receiver.
	kit.bar(Vector3(0.0, 2.68, 2.78), Vector3(0.0, 3.28, 2.78), 0.22, teal)
	var axis := Vector3(-0.62, 0.72, -0.31).normalized()
	var dish := Vector3(0.0, 3.25, 2.78)
	kit.lathe(dish, axis, PackedVector2Array([Vector2(0.11, 0.0), Vector2(0.83, 0.33),
			Vector2(0.82, 0.43), Vector2(0.11, 0.1)]), 12, PackedColorArray([WHITE, paint, BoatModels.TIN]))
	kit.bar(dish, dish + axis, 0.09, GOLD)
	kit.ellipsoid(dish + axis, Vector3.ONE * 0.16, 4, 8, paint)


## Two scalloped foam curls. The rig places the origin on the stern's waterline.
static func wake(beam: float, sailing: SailingDef) -> ArrayMesh:
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, side * 0.47)
		var root := Vector3(side * beam * 0.66, 0.0, -0.22)
		for k: int in 5:
			var p: Vector3 = root + turn.z * (sailing.wake_spacing * float(k) * 1.35)
			var width: float = sailing.wake_line_width * (1.1 - 0.16 * k)
			kit.ellipsoid(p, Vector3(width, width * 0.73, width * 2.3), 3, 6, WHITE, turn)
		kit.ellipsoid(root + turn.z * 2.1, Vector3.ONE * sailing.spray_size, 3, 5, WHITE)
	return kit.commit()


## A gold captain's star for passing sea trials and buying the signature fitting.
static func star() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.65
	kit.bar(Vector3.ZERO, Vector3.UP * 0.48, 0.075, GOLD)
	var edge := PackedVector3Array()
	for j: int in 10:
		var a: float = TAU * float(j) / 10.0
		edge.append(Vector3.UP * 0.5 + Vector3(sin(a), cos(a), 0.0) * (0.51 if j % 2 == 0 else 0.24))
	for side: float in [-1.0, 1.0]:
		var face := Vector3.BACK * side
		var center: Vector3 = Vector3.UP * 0.5 + face * 0.19
		for j: int in 10:
			kit.tri(center, edge[j], edge[(j + 1) % 10], GOLD if j % 2 == 0 else Color("ffec86"), face)
	return kit.commit()
