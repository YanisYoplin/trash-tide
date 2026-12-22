class_name DeckMap
extends RefCounted
## Where you can walk on a boat (Phase 5.5): a simple map of the deck in the
## boat's own space (x = across, z = along the hull, bow toward -z, y = up).
## No physics engine: like the boat itself, walking is a little bit of maths.
##
## The map answers one question: "how high is the solid stuff at this spot?"
## (surface_at). The deck walker uses that for everything:
##   * the main deck       = the inside of the hull at `floor_y`
##   * the rail            = a thin band around the hull's edge as high as the
##                           gunwale (plus any railing): you can't walk through
##                           it, but you CAN jump over it (and fall in the sea)
##   * bridge deck         = the solid roof of the tapered deckhouse, with
##                           guard rails open at the stair landing
##   * other raised floors = rectangles with a height at each end, so a stair
##                           is just a ramp
##   * things on deck      = solid boxes with a top (the Recycler, the mast,
##                           a cabin): walk around them, or jump on a low one
##   * beyond the rail     = the sea (-INF): you fall in
##
## BoatModels builds one per boat from the same numbers it builds the hull
## with, so the map always matches what you see.
##
## Pure logic: no nodes, no autoloads (the tests and the pace bot use it).

## How far outside the deck's edge the rail band reaches (m).
const RAIL_BAND: float = 0.28

## The hull: (z, half width, gunwale y, keel y) along its length, bow first
## (BoatModels' station table).
var stations: Array[Vector4] = []
## Height of the main deck.
var floor_y: float = 0.0
## The deck is this much narrower than the hull on each side (the inner wall).
var wall: float = 0.06
## How far the deck's planks are pulled in from the hull (BoatModels uses 0.93).
var deck_share: float = 0.93
## Extra height of a railing on top of the gunwale (0 = just the gunwale).
var rail_extra: float = 0.0
## The deck stops this far short of the bow and stern stations (pointy bows
## are too narrow to stand in).
var bow_trim: float = 0.0
var stern_trim: float = 0.0
## Raised floors: (x0, z0, x1, z1) and the floor height at z0 and at z1.
var areas := PackedVector4Array()
var area_y := PackedVector2Array()
## The bridge follows the hull, not a rectangle. Each sample is the
## half-width of the deckhouse wall at an evenly spaced roof section.
var bridge_widths := PackedFloat32Array()
var bridge_front: float = 0.0
var bridge_back: float = 0.0
var bridge_y: float = 0.0
var stair_half_width: float = 0.0
## Top bars on the bridge and stair. Both sides mirror each other, so
## we keep only the starboard half and test against the absolute x.
var guard_starts := PackedVector3Array()
var guard_ends := PackedVector3Array()
## Solid things: (x0, z0, x1, z1) and how high their top is.
var blocks := PackedVector4Array()
var block_top := PackedFloat32Array()
## The first this-many blocks belong to the boat; the rest are gear (the
## Recycler, the crane) that the walker swaps when you upgrade.
var boat_blocks: int = 0
## Where you land after falling overboard (the middle of the deck).
var center := Vector3.ZERO
## The way from the deck centre to the tiller on ships where a straight walk
## doesn't get there (up a stair): spots to walk through in order. Empty =
## walk straight. (The tests and the pace bot use it.)
var waypoints := PackedVector3Array()


## Adds a raised floor (or a ramp: different heights at its two ends).
func add_area(x0: float, z0: float, x1: float, z1: float, y_at_z0: float, y_at_z1: float) -> void:
	areas.append(Vector4(minf(x0, x1), minf(z0, z1), maxf(x0, x1), maxf(z0, z1)))
	area_y.append(Vector2(y_at_z0, y_at_z1) if z0 <= z1 else Vector2(y_at_z1, y_at_z0))


## Adds something solid on the deck: a box of `size` (x, z) centred on `at`,
## whose top is at height `top`.
func add_block(at: Vector2, size: Vector2, top: float) -> void:
	var h: Vector2 = size.abs() * 0.5
	blocks.append(Vector4(at.x - h.x, at.y - h.y, at.x + h.x, at.y + h.y))
	block_top.append(top)


## Marks every block so far as part of the boat (gear added later can be swapped).
func seal() -> void:
	boat_blocks = blocks.size()


## Drops the gear blocks (keeps the boat's own).
func clear_gear() -> void:
	blocks.resize(boat_blocks)
	block_top.resize(boat_blocks)


## Front and back ends of the walkable deck (z).
func deck_z_range() -> Vector2:
	if stations.is_empty():
		return Vector2.ZERO
	return Vector2(stations[0].x + bow_trim, stations[stations.size() - 1].x - stern_trim)


## Half the width of the walkable deck at `z` (0 outside it).
func deck_half_width(z: float) -> float:
	var zr: Vector2 = deck_z_range()
	if z < zr.x or z > zr.y:
		return 0.0
	return maxf(_hull_half_width(z) * deck_share - wall, 0.0)


## How high the gunwale (plus railing) is at `z`.
func rail_top(z: float) -> float:
	return _gunwale(z) + 0.035 + rail_extra


## A top bar slopes on the stairs, so keep the height at both ends.
func add_guard(a: Vector3, b: Vector3) -> void:
	guard_starts.append(a)
	guard_ends.append(b)


## Find the nearest point along each bar in plan view. At a corner we
## need to clear BOTH bars, including where the stair meets the bridge.
func _guard_at(x: float, z: float, radius: float) -> float:
	var h: float = -INF
	var point := Vector2(absf(x), z)
	for i: int in guard_starts.size():
		var a: Vector3 = guard_starts[i]
		var b: Vector3 = guard_ends[i]
		if z < minf(a.z, b.z) - radius or z > maxf(a.z, b.z) + radius:
			continue
		var offset: Vector2 = point - Vector2(a.x, a.z)
		var span := Vector2(b.x - a.x, b.z - a.z)
		var u: float = clampf(offset.dot(span) / span.length_squared(), 0.0, 1.0)
		if offset.distance_squared_to(span * u) <= radius * radius:
			h = maxf(h, lerpf(a.y, b.y, u))
	return h


## The whole house is solid up to its roof. Leave the last step of
## the stairs clear so your body can approach the landing from below.
func _on_house(x: float, z: float, radius: float) -> bool:
	if bridge_widths.is_empty() or z < bridge_front - radius or z > bridge_back + radius:
		return false
	if z < bridge_front and absf(x) <= stair_half_width:
		return false
	var last: int = bridge_widths.size() - 1
	var u: float = clampf((z - bridge_front) / (bridge_back - bridge_front), 0.0, 1.0) * last
	var i: int = mini(floori(u), last - 1)
	return absf(x) <= lerpf(bridge_widths[i], bridge_widths[i + 1], u - i) + radius


## How high the solid stuff is at (x, z), for something `radius` wide:
##   a height       = the floor or the top of something there
##   -INF           = open sea
## Blocks count when you'd touch them (they're widened by `radius`), the
## deck's edge is pulled in by `radius`.
func surface_at(x: float, z: float, radius: float = 0.0) -> float:
	return maxf(solid_at(x, z, radius), rail_at(x, z, radius))


## Check walls and floors separately: vaulting a rail must never let
## you through a wall or a piece of equipment behind it.
func solid_at(x: float, z: float, radius: float) -> float:
	var h: float = bridge_y if _on_house(x, z, radius) else -INF
	var zr: Vector2 = deck_z_range()
	var dhw: float = deck_half_width(z)
	var on_deck: bool = dhw > radius and absf(x) <= dhw - radius \
			and z >= zr.x + radius and z <= zr.y - radius
	for i: int in areas.size():
		var r: Vector4 = areas[i]
		if x >= r.x and x <= r.z and z >= r.y and z <= r.w:
			var u: float = 0.0 if r.w - r.y < 1e-4 else (z - r.y) / (r.w - r.y)
			h = maxf(h, lerpf(area_y[i].x, area_y[i].y, u))
	if on_deck:
		h = maxf(h, floor_y)
	for i: int in blocks.size():
		var b: Vector4 = blocks[i]
		if x >= b.x - radius and x <= b.z + radius and z >= b.y - radius and z <= b.w + radius:
			h = maxf(h, block_top[i])
	return h


## The raised rails take priority. The lower gunwale ends at the house,
## so don't leave a phantom ledge below the bridge after jumping off.
func rail_at(x: float, z: float, radius: float = 0.0) -> float:
	if not guard_starts.is_empty():
		var guard: float = _guard_at(x, z, radius)
		if guard > -INF or z >= bridge_front:
			return guard
	var zr: Vector2 = deck_z_range()
	var dhw: float = deck_half_width(z)
	if dhw > radius and absf(x) <= dhw - radius and z >= zr.x + radius and z <= zr.y - radius:
		return -INF
	for r: Vector4 in areas:
		if x >= r.x and x <= r.z and z >= r.y and z <= r.w:
			return -INF
	if not _in_rail_band(x, z, radius):
		return -INF
	return rail_top(clampf(z, stations[0].x, stations[stations.size() - 1].x))


## True if (x, z) is anywhere over the boat (deck, rail or a raised floor).
func over_boat(x: float, z: float) -> bool:
	return surface_at(x, z) > -INF


## A safe spot near `p` on the main deck (used if a boat swap leaves you
## standing inside something).
func nearest_deck_spot(p: Vector3, radius: float) -> Vector3:
	var zr: Vector2 = deck_z_range()
	var z: float = clampf(p.z, zr.x + radius, zr.y - radius)
	var hw: float = maxf(deck_half_width(z) - radius, 0.0)
	return Vector3(clampf(p.x, -hw, hw), floor_y, z)


func _in_rail_band(x: float, z: float, radius: float) -> bool:
	if stations.is_empty():
		return false
	var z0: float = stations[0].x
	var z1: float = stations[stations.size() - 1].x
	if z < z0 - RAIL_BAND or z > z1 + RAIL_BAND:
		return false
	var hw: float = _hull_half_width(clampf(z, z0, z1))
	return absf(x) <= hw + RAIL_BAND + radius


func _hull_half_width(z: float) -> float:
	var n: int = stations.size()
	if n == 0:
		return 0.0
	if z <= stations[0].x:
		return stations[0].y
	for i: int in n - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / maxf(b.x - a.x, 1e-4))
	return stations[n - 1].y


func _gunwale(z: float) -> float:
	var n: int = stations.size()
	if n == 0:
		return floor_y
	if z <= stations[0].x:
		return stations[0].z
	for i: int in n - 1:
		var a: Vector4 = stations[i]
		var b: Vector4 = stations[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.z, b.z, (z - a.x) / maxf(b.x - a.x, 1e-4))
	return stations[n - 1].z
