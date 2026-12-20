class_name HullShape
extends RefCounted
## The shape of a boat where it meets the water, seen from above, and the
## two things built on it:
##
##   * the FOOTPRINT: points around the waterline (plus a line down the
##     middle) that are checked against the trash grid before the boat moves.
##     If any of them would land on a cell with trash, the boat can't go there.
##   * the REACH zone: everything within `reach` meters of the hull. Your
##     stretchy cartoon arms can grab any trash in it. It's a "capsule" (a
##     rounded stick) around the hull, drawn as a dashed line on the water.
##
## Boat space: +X = right (starboard), Z runs along the hull, bow toward -Z.
## Points on the sea are Vector2(world X, world Z).

## Points around the waterline and down the middle of the footprint.
const OUTLINE_POINTS: int = 24
const CENTER_SPACING: float = 0.5
## A new hull clears trash this far past its waterline (m), so it never starts stuck.
const HULL_CLEAR_MARGIN: float = 0.35


## The footprint (boat space X/Z), pulled in by `BoatDef.footprint_inset`.
## The outline matches the foam ring the ocean shader draws around the hull:
## an oval that pinches in toward the pointy bow. `size` shrinks it (Narrow
## Keel on the sea chart: a slimmer hull slips through tighter gaps).
static func footprint(d: BoatDef, size: float = 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hw: float = maxf((d.waterline_half_width - d.footprint_inset) * size, 0.05)
	var hl: float = maxf((d.waterline_half_length - d.footprint_inset) * size, 0.05)
	for i: int in OUTLINE_POINTS:
		var a: float = TAU * float(i) / float(OUTLINE_POINTS)
		var ex: float = hw * cos(a)
		var ez: float = hl * sin(a)
		var bow: float = clampf(-ez / hl, 0.0, 1.0)
		pts.append(Vector2(ex * (1.0 - d.waterline_bow_pinch * bow * bow), ez + d.waterline_center_offset))
	var n: int = maxi(ceili(2.0 * hl / CENTER_SPACING), 1)
	for i: int in n + 1:
		pts.append(Vector2(0.0, lerpf(-hl, hl, float(i) / float(n)) + d.waterline_center_offset))
	return pts


## Where a boat-space point lands on the sea, for a boat at `x, z` facing `heading`.
static func to_world(p: Vector2, x: float, z: float, heading: float) -> Vector2:
	var c: float = cos(heading)
	var s: float = sin(heading)
	# Same turn as Basis(Vector3.UP, heading) applied to (p.x, 0, p.y).
	return Vector2(x + c * p.x + s * p.y, z - s * p.x + c * p.y)


## The reach capsule's middle line (its two end points on the sea, packed as
## ax, az, bx, bz) for a boat at `origin` facing `heading`.
static func reach_segment(d: BoatDef, origin: Vector3, heading: float) -> Vector4:
	var half: float = maxf(d.waterline_half_length - d.waterline_half_width, 0.0)
	var a: Vector2 = to_world(Vector2(0.0, d.waterline_center_offset - half), origin.x, origin.z, heading)
	var b: Vector2 = to_world(Vector2(0.0, d.waterline_center_offset + half), origin.x, origin.z, heading)
	return Vector4(a.x, a.y, b.x, b.y)


## The hull itself as a capsule (same middle line as the reach zone). When you
## buy a bigger boat, every piece inside it is cleared (and paid for).
static func hull_segment(d: BoatDef, origin: Vector3, heading: float) -> Vector4:
	return reach_segment(d, origin, heading)


## Radius of that capsule: a little past the waterline so the new hull fits.
static func hull_clear_radius(d: BoatDef) -> float:
	return d.waterline_half_width + HULL_CLEAR_MARGIN


## How far a point can be from the reach capsule's middle line and still be
## in reach: the hull's half width plus the tool's reach.
static func reach_radius(d: BoatDef, reach: float) -> float:
	return d.waterline_half_width + reach


## Flat distance from point `p` to the line from (seg.x, seg.y) to (seg.z, seg.w).
static func distance_to_segment(p: Vector2, seg: Vector4) -> float:
	var a := Vector2(seg.x, seg.y)
	var ab := Vector2(seg.z, seg.w) - a
	var len2: float = ab.length_squared()
	var t: float = 0.0 if len2 < 1e-9 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## The point nearest to `p` that is still within `radius` of the segment
## (p itself if it already is). Used to show how far a "too far" swipe gets.
static func clamp_to_reach(p: Vector2, seg: Vector4, radius: float) -> Vector2:
	var a := Vector2(seg.x, seg.y)
	var ab := Vector2(seg.z, seg.w) - a
	var len2: float = ab.length_squared()
	var t: float = 0.0 if len2 < 1e-9 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	var c: Vector2 = a + ab * t
	var off: Vector2 = p - c
	if off.length() <= radius:
		return p
	return c + off.normalized() * radius
