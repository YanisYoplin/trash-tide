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
##   * raised floors       = rectangles with a height at each end, so a stair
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


## How high the solid stuff is at (x, z), for something `radius` wide:
##   a height       = the floor or the top of something there
##   -INF           = open sea
## Blocks count when you'd touch them (they're widened by `radius`), the
## deck's edge is pulled in by `radius`.
func surface_at(x: float, z: float, radius: float = 0.0) -> float:
	var h: float = -INF
	var zr: Vector2 = deck_z_range()
	var dhw: float = deck_half_width(z)
	var on_deck: bool = dhw > radius and absf(x) <= dhw - radius \
			and z >= zr.x + radius and z <= zr.y - radius
	var in_area: bool = false
	for i: int in areas.size():
		var r: Vector4 = areas[i]
		if x >= r.x and x <= r.z and z >= r.y and z <= r.w:
			var u: float = 0.0 if r.w - r.y < 1e-4 else (z - r.y) / (r.w - r.y)
			h = maxf(h, lerpf(area_y[i].x, area_y[i].y, u))
			in_area = true
	if on_deck:
		h = maxf(h, floor_y)
	elif not in_area and _in_rail_band(x, z, radius):
		h = rail_top(clampf(z, stations[0].x, stations[stations.size() - 1].x))
	for i: int in blocks.size():
		var b: Vector4 = blocks[i]
		if x >= b.x - radius and x <= b.z + radius and z >= b.y - radius and z <= b.w + radius:
			h = maxf(h, block_top[i])
	return h


## The rail's top if (x, z) is on the rail band and nothing else is there to
## stand on; -INF otherwise. You never just step onto the rail: you have to
## jump over it.
func rail_at(x: float, z: float, radius: float = 0.0) -> float:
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
