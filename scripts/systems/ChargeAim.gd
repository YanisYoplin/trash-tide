class_name ChargeAim
extends RefCounted
## Where a Depth Charge Rack aims (Phase 5.5). Pure math, no nodes: the
## racks (DepthCharges), the tests and the pace simulator all use it.


## From `here` with the bow at `heading`, look out to side `s` (+1 =
## starboard/right, -1 = port/left) in a fan of spots `near`..`far` m away,
## and return the one whose blast (`radius`) would take the most trash, at
## least `late_def.charge_min_pieces`. Spots close to one already `chosen`
## this volley are skipped. Vector2.INF = nothing worth a barrel.
static func find_target(trash: TrashField, late_def: LateGameDef, here: Vector2, heading: float, s: float,
		near: float, far: float, radius: float, chosen: PackedVector2Array) -> Vector2:
	var spacing: float = radius * 1.5
	var target: Vector2 = _search(trash, late_def, here, heading, s, near, far, radius, chosen, spacing)
	# Try the usual spread first. If huge blasts have crowded out a rack,
	# allow some overlap rather than firing fewer barrels after an upgrade.
	if target == Vector2.INF and not chosen.is_empty() and spacing > late_def.charge_spacing_cap:
		return _search(trash, late_def, here, heading, s, near, far, radius, chosen, late_def.charge_spacing_cap)
	return target


static func _search(trash: TrashField, late_def: LateGameDef, here: Vector2, heading: float, s: float,
		near: float, far: float, radius: float, chosen: PackedVector2Array, spacing: float) -> Vector2:
	var right := Vector2(cos(heading), -sin(heading))
	var bow := Vector2(-sin(heading), -cos(heading))
	var spread: float = deg_to_rad(late_def.charge_search_spread_deg)
	var best_n: int = late_def.charge_min_pieces - 1
	var best := Vector2.INF
	var angles: int = maxi(late_def.charge_search_angles, 2)
	var rings: int = maxi(late_def.charge_search_rings, 1)
	for ai: int in angles:
		var a: float = lerpf(-spread, spread, float(ai) / float(angles - 1))
		var out: Vector2 = right * (s * cos(a)) + bow * sin(a)
		for ri: int in rings:
			var p: Vector2 = here + out * lerpf(near, far, (float(ri) + 0.5) / float(rings))
			var taken: bool = false
			for c: Vector2 in chosen:
				taken = taken or c.distance_to(p) < spacing
			if taken:
				continue
			var n: int = trash.count_near(p.x, p.y, radius)
			if n > best_n:
				best_n = n
				best = p
	return best
