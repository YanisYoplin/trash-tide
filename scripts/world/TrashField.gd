class_name TrashField
extends RefCounted
## The trash grid: the ONE place that knows where every piece of trash is
## (spec sections 3.3 and 4.1). Renderers and tools only read from it or ask
## it to change; nothing else keeps its own copy of the truth.
##
## The ocean is a square of `size x size` cells (about 1 m each). Per cell:
##   count[i]      how many pieces float there (0 = clear water)
##   type_mix[i]   the cell's dominant trash type (low 4 bits) + a "valuable
##                 cache" flag (top bit)
##   clean_age[i]  how long ago the cell was cleaned (0 = just now, 255 = long
##                 ago): the renderer fades fresh cells from murky to blue
##   alive[i]      which of the cell's 32 "slots" still hold a piece (1 bit each)
##
## Every slot has its own fixed spot in the cell, spin, size and trash type,
## all worked out from a hash of (cell, slot). So the field never has to store
## per-piece data, yet a piece always looks the same and is worth the same.
##
## Cell (x, z) has index z * size + x. Cell x runs along world X, z along world Z.
## World (0, 0) is the middle of the grid, where the boat starts.

# Whole-number division that rounds down is used on purpose in this file.
@warning_ignore_start("integer_division")

const SLOTS: int = 32 ## Most pieces a cell can hold (one bit each in `alive`).
const SLOT_GRID: int = 6 ## Slots sit on a jittered 6 x 6 pattern inside the cell.
const SLOT_SPOTS: int = SLOT_GRID * SLOT_GRID
const SLOT_JITTER: float = 0.75 ## How far a piece wanders from its spot (fraction of a spot).
const TYPE_MASK: int = 0x0F
const CACHE_FLAG: int = 0x80
const MASK32: int = 0xFFFFFFFF
## clean_age value for water that has been clean for a long time.
const CLEAN_AGE_SETTLED: int = 255
## Hash "salts": different numbers give independent random values.
const SALT_SPOT: int = 11
const SALT_LOOK: int = 13
const SALT_TYPE: int = 17
const SALT_FIX: int = 23

## The order in which a cell fills its 36 spots: each new piece takes the spot
## farthest from the ones already used (wrapping around the cell edges), so
## even 3 or 4 pieces spread out nicely. Each cell then flips, turns and
## shifts this order its own way (288 variants), so no pattern repeats.
static var _spot_order: PackedByteArray = _make_spot_order()

var size: int = 0
var cell_size: float = 1.0
var origin := Vector2.ZERO ## World X/Z of the outer corner of cell (0, 0).
var field_seed: int = 0
var chunk_size: int = 16
var chunks_per_side: int = 0

var count := PackedByteArray()
var type_mix := PackedByteArray()
var clean_age := PackedByteArray()
var alive := PackedInt32Array()
var chunk_counts := PackedInt32Array()

## Running totals: kept up to date on every change, never re-counted per frame.
var total_trash: int = 0
var remaining: int = 0
var removed: int = 0
var trash_cells: int = 0

var types: Array[TrashType] = []
var navigable_threshold: int = 0

## Change log for the renderers, emptied by them once per frame.
## pending_removed holds slot keys (cell index * 32 + slot) of pieces taken out.
var pending_removed := PackedInt32Array()
var pending_removed_types := PackedByteArray()
## Cells changed since the last clear_dirty() (zero size = nothing changed).
var dirty_rect := Rect2i()
## Cells that became clean water since the last clear_dirty() (cell indices).
var newly_cleaned := PackedInt32Array()

## Ploughing (Phase 5.5): a boat shoves trash aside instead of stopping.
## A moved piece keeps its type: type_override remembers it per slot
## (cell index * 32 + slot); NO_OVERRIDE = the slot's own hashed type.
const NO_OVERRIDE: int = 255
var type_override := PackedByteArray()
## Pieces put into new slots since the last clear_dirty() (keys and types).
var pending_added := PackedInt32Array()
var pending_added_types := PackedByteArray()
## Moves since the last clear_dirty(): pairs of (from key, to key).
var pending_moves := PackedInt32Array()
## Cells emptied by ploughing: they fade to clean blue, but get no sparkles
## (nothing was cleaned up, the trash only moved).
var quietly_emptied := PackedInt32Array()

var _mix_cdf := PackedFloat32Array()
var _dominant_cdf := PackedFloat32Array()
var _cache_cdf := PackedFloat32Array()
var _dominant_share: float = 0.55
var _cache_share: float = 0.3


# =============================================================================
# Building the ocean
# =============================================================================

## Fills the grid from the balance settings. Same seed = same ocean, always.
func generate(b: BalanceDef) -> void:
	size = maxi(b.grid_size, 8)
	cell_size = maxf(b.cell_size, 0.1)
	origin = Vector2(-0.5 * float(size) * cell_size, -0.5 * float(size) * cell_size)
	field_seed = b.field_seed
	chunk_size = maxi(b.chunk_size, 4)
	chunks_per_side = ceili(float(size) / float(chunk_size))
	navigable_threshold = b.navigable_threshold
	types = b.trash_types.duplicate()
	if types.is_empty():
		types.append(TrashType.new())
	_dominant_share = b.dominant_share
	_cache_share = b.cache_dominant_share
	_build_type_tables()

	var n: int = size * size
	count.resize(n)
	count.fill(0)
	type_mix.resize(n)
	type_mix.fill(0)
	clean_age.resize(n)
	clean_age.fill(0)
	alive.resize(n)
	alive.fill(0)
	type_override.resize(n * SLOTS)
	type_override.fill(NO_OVERRIDE)
	pending_added.clear()
	pending_added_types.clear()
	pending_moves.clear()
	quietly_emptied.clear()
	pending_removed.clear()
	pending_removed_types.clear()
	newly_cleaned.clear()
	dirty_rect = Rect2i()

	var weights: PackedFloat32Array = _density_weights(b)
	_assign_counts(b, weights)
	_place_lucky_duck(b)

	# Slots 0..count-1 start alive. Totals and per-chunk sums follow.
	chunk_counts.resize(chunks_per_side * chunks_per_side)
	chunk_counts.fill(0)
	total_trash = 0
	trash_cells = 0
	for i: int in n:
		var c: int = count[i]
		if c == 0:
			clean_age[i] = CLEAN_AGE_SETTLED
			continue
		alive[i] = _low_bits(c)
		total_trash += c
		trash_cells += 1
		chunk_counts[chunk_of_index(i)] += c
	remaining = total_trash
	removed = 0


## Per-cell "how much trash belongs here" (0 = none, about 1 = densest).
## -1 marks the clear starting pocket.
func _density_weights(b: BalanceDef) -> PackedFloat32Array:
	# Godot fills these noise images in native code: much faster than asking
	# for 150,000 noise values one by one from a script.
	var patch := FastNoiseLite.new()
	patch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patch.seed = field_seed
	patch.frequency = b.patch_frequency * cell_size
	patch.fractal_type = FastNoiseLite.FRACTAL_FBM
	patch.fractal_octaves = b.patch_octaves
	var patch_px: PackedByteArray = patch.get_image(size, size, false, false, true).get_data()

	var channel := FastNoiseLite.new()
	channel.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	channel.seed = field_seed + 1
	channel.frequency = b.channel_frequency * cell_size
	channel.fractal_type = FastNoiseLite.FRACTAL_FBM
	channel.fractal_octaves = 2
	var channel_px: PackedByteArray = channel.get_image(size, size, false, false, false).get_data()

	var cache := FastNoiseLite.new()
	cache.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cache.seed = field_seed + 2
	cache.frequency = b.cache_frequency * cell_size
	var cache_px: PackedByteArray = cache.get_image(size, size, false, false, true).get_data()

	# Dominant-type regions: Voronoi cells, each with one random value.
	var region := FastNoiseLite.new()
	region.noise_type = FastNoiseLite.TYPE_CELLULAR
	region.seed = field_seed + 3
	region.frequency = b.type_region_frequency * cell_size
	region.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	region.cellular_jitter = 1.0
	var region_px: PackedByteArray = region.get_image(size, size, false, false, false).get_data()

	var n: int = size * size
	var w := PackedFloat32Array()
	w.resize(n)
	var pocket_r2: float = b.start_pocket_radius * b.start_pocket_radius
	var spawn_r: float = maxf(b.spawn_area_radius, b.start_pocket_radius + 0.01)
	var inv_255: float = 1.0 / 255.0
	var half: float = 0.5 * float(size)
	for z: int in size:
		var cz: float = (float(z) + 0.5 - half) * cell_size
		for x: int in size:
			var i: int = z * size + x
			var cx: float = (float(x) + 0.5 - half) * cell_size
			var r2: float = cx * cx + cz * cz
			if r2 < pocket_r2:
				w[i] = -1.0
				continue
			var d: float = pow(float(patch_px[i]) * inv_255, b.patch_contrast)
			# Channels: thin winding lanes where the channel noise crosses zero.
			var ch: float = absf(float(channel_px[i]) * inv_255 * 2.0 - 1.0)
			d *= lerpf(b.channel_floor, 1.0, smoothstep(0.0, b.channel_width, ch))
			var h: int = _hash(i, 0, SALT_FIX)
			d *= 1.0 + (_unit(h) - 0.5) * 2.0 * b.cell_jitter
			# A friendly, even field around the spawn point for first impressions.
			var r: float = sqrt(r2)
			if r < spawn_r:
				var k: float = smoothstep(b.start_pocket_radius, spawn_r, r)
				d = lerpf(b.spawn_area_density, d, k)
			# Rare caches of valuable trash.
			var dominant: int
			if float(cache_px[i]) * inv_255 > b.cache_threshold and r > spawn_r:
				d += b.cache_density_boost
				dominant = _pick(_cache_cdf, _unit(_hash(i, 1, SALT_FIX))) | CACHE_FLAG
			elif _unit(_hash(i, 2, SALT_FIX)) < b.type_region_purity:
				dominant = _pick(_dominant_cdf, float(region_px[i]) * inv_255)
			else:
				dominant = _pick(_dominant_cdf, _unit(_hash(i, 3, SALT_FIX)))
			type_mix[i] = dominant
			w[i] = maxf(d, 0.0)
	return w


## Turns weights into whole piece counts that add up to EXACTLY total_trash.
##   count = min_per_cell + round(scale * weight), capped at max_per_cell
## The scale is found with a binary search on a histogram of the weights (fast),
## rounding is random-but-seeded (so it is fair on average), and the last few
## pieces are handed out or taken back one by one in a fixed shuffled order.
func _assign_counts(b: BalanceDef, w: PackedFloat32Array) -> void:
	var n: int = w.size()
	var lo_c: int = clampi(b.min_per_cell, 0, SLOTS)
	var hi_c: int = clampi(b.max_per_cell, maxi(lo_c, 1), SLOTS)
	var span: int = hi_c - lo_c
	const BINS: int = 2048
	var max_w: float = 0.0
	var trash_n: int = 0
	for i: int in n:
		if w[i] >= 0.0:
			trash_n += 1
			max_w = maxf(max_w, w[i])
	max_w = maxf(max_w, 1e-6)
	var hist := PackedInt32Array()
	hist.resize(BINS)
	for i: int in n:
		if w[i] >= 0.0:
			hist[mini(int(w[i] / max_w * float(BINS)), BINS - 1)] += 1
	var goal: int = mini(b.total_trash, trash_n * hi_c)
	var base: int = trash_n * lo_c
	var lo_s: float = 0.0
	var hi_s: float = float(span) * 4.0 / max_w + 1.0
	for _iter: int in 48:
		var s: float = 0.5 * (lo_s + hi_s)
		var expected: float = float(base)
		for bin: int in BINS:
			var c: int = hist[bin]
			if c > 0:
				var wb: float = (float(bin) + 0.5) / float(BINS) * max_w
				expected += float(c) * minf(s * wb, float(span))
		if expected > float(goal):
			hi_s = s
		else:
			lo_s = s
	var scale: float = 0.5 * (lo_s + hi_s)

	var total: int = 0
	for i: int in n:
		if w[i] < 0.0:
			continue
		var r: float = _unit(_hash(i, 4, SALT_FIX))
		var c: int = lo_c + mini(int(floor(scale * w[i] + r)), span)
		count[i] = c
		total += c
	# Fix the small leftover difference, visiting cells in a fixed shuffled order.
	var diff: int = goal - total
	var stride: int = _coprime_stride(n)
	var start: int = _hash(field_seed, 5, SALT_FIX) % n
	var guard: int = 0
	var idx: int = start
	while diff != 0 and guard < n * 2:
		if w[idx] >= 0.0:
			var c: int = count[idx]
			if diff > 0 and c < hi_c:
				count[idx] = c + 1
				diff -= 1
			elif diff < 0 and c > lo_c:
				count[idx] = c - 1
				diff += 1
		idx = (idx + stride) % n
		guard += 1


## One guaranteed golden duck near the start (a sparkly reason to set sail).
## It simply turns slot 0 of one cell into a duck, so the total never changes.
func _place_lucky_duck(b: BalanceDef) -> void:
	_lucky_cell = -1
	_lucky_slot = -1
	if _jackpot_type() < 0 or b.lucky_duck_distance <= 0.0:
		return
	var ang: float = deg_to_rad(b.lucky_duck_angle_deg)
	var cell: Vector2i = world_to_cell(sin(ang) * b.lucky_duck_distance, -cos(ang) * b.lucky_duck_distance)
	if not in_bounds(cell):
		return
	var i: int = index_of(cell)
	if count[i] == 0:
		return
	_lucky_cell = i
	_lucky_slot = 0


## The guaranteed duck: cell index and slot (-1 when there is none).
var _lucky_cell: int = -1
var _lucky_slot: int = -1


func lucky_duck() -> Vector2i:
	return Vector2i(_lucky_cell, _lucky_slot)


func _jackpot_type() -> int:
	for t: int in types.size():
		if types[t].is_jackpot:
			return t
	return -1


func _build_type_tables() -> void:
	var mix := PackedFloat32Array()
	var dom := PackedFloat32Array()
	var cache := PackedFloat32Array()
	for t: TrashType in types:
		mix.append(maxf(t.rarity_weight, 0.0))
		dom.append(maxf(t.rarity_weight, 0.0) if t.can_dominate else 0.0)
		cache.append(maxf(t.cache_weight, 0.0))
	_mix_cdf = _to_cdf(mix)
	_dominant_cdf = _to_cdf(dom)
	_cache_cdf = _to_cdf(cache)


static func _to_cdf(weights: PackedFloat32Array) -> PackedFloat32Array:
	var cdf := PackedFloat32Array()
	var total: float = 0.0
	for v: float in weights:
		total += v
	var acc: float = 0.0
	var last_real: int = 0
	for i: int in weights.size():
		acc += weights[i]
		if weights[i] > 0.0:
			last_real = i
		cdf.append(acc / total if total > 0.0 else 1.0)
	# Rounding must never leave a gap at the top of the table.
	for i: int in range(last_real, cdf.size()):
		cdf[i] = 1.0
	return cdf


## Picks an index from a cumulative table with a 0..1 number.
## Entries with zero weight (the table doesn't grow there) are never picked.
static func _pick(cdf: PackedFloat32Array, u: float) -> int:
	var prev: float = 0.0
	var last_real: int = 0
	for i: int in cdf.size():
		if cdf[i] > prev:
			last_real = i
			if u < cdf[i]:
				return i
		prev = cdf[i]
	return last_real


# =============================================================================
# Reading the field
# =============================================================================

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size and cell.y < size


func world_to_cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - origin.x) / cell_size), floori((z - origin.y) / cell_size))


func index_of(cell: Vector2i) -> int:
	return cell.y * size + cell.x


func cell_of_index(i: int) -> Vector2i:
	return Vector2i(i % size, i / size)


func cell_center(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


func chunk_of_index(i: int) -> int:
	var x: int = i % size
	var z: int = i / size
	return (z / chunk_size) * chunks_per_side + (x / chunk_size)


## Cell rectangle covered by a chunk (clipped to the grid).
func chunk_rect(chunk: int) -> Rect2i:
	var cx: int = (chunk % chunks_per_side) * chunk_size
	var cz: int = (chunk / chunks_per_side) * chunk_size
	return Rect2i(cx, cz, mini(chunk_size, size - cx), mini(chunk_size, size - cz))


func pieces_at(cell: Vector2i) -> int:
	return count[index_of(cell)] if in_bounds(cell) else 0


## Can a boat float here? (Outside the grid never counts as open water.)
func is_navigable(cell: Vector2i) -> bool:
	return in_bounds(cell) and count[index_of(cell)] <= navigable_threshold


func is_slot_alive(cell_index: int, slot: int) -> bool:
	return (alive[cell_index] >> slot) & 1 == 1


## Share of all trash removed, 0..100.
func percent_cleaned() -> float:
	if total_trash <= 0:
		return 100.0
	return 100.0 * float(removed) / float(total_trash)


func dominant_type(cell_index: int) -> int:
	return type_mix[cell_index] & TYPE_MASK


## Where a slot's piece rests, in world X/Z (before the waves move it).
func slot_position(cell_index: int, slot: int) -> Vector2:
	var v: int = _hash(cell_index, 0, SALT_SPOT)
	var g: int = _spot_order[slot % SLOT_SPOTS]
	var gx: int = g % SLOT_GRID
	var gz: int = g / SLOT_GRID
	if v & 1:
		gx = SLOT_GRID - 1 - gx
	if v & 2:
		gz = SLOT_GRID - 1 - gz
	if v & 4:
		var swap: int = gx
		gx = gz
		gz = swap
	gx = (gx + (v >> 3)) % SLOT_GRID
	gz = (gz + (v >> 11)) % SLOT_GRID
	var h: int = _hash(cell_index, slot, SALT_SPOT)
	var jx: float = (float(h & 0xFFFF) / 65535.0 - 0.5) * SLOT_JITTER
	var jz: float = (float((h >> 16) & 0xFFFF) / 65535.0 - 0.5) * SLOT_JITTER
	var fx: float = (float(gx) + 0.5 + jx) / float(SLOT_GRID)
	var fz: float = (float(gz) + 0.5 + jz) / float(SLOT_GRID)
	var cx: int = cell_index % size
	var cz: int = cell_index / size
	return origin + Vector2((float(cx) + fx) * cell_size, (float(cz) + fz) * cell_size)


## A slot's looks: x = spin (radians), y = size roll 0..1, z = bob phase 0..1,
## w = a spare random number 0..1 (paint choice, wobble).
func slot_look(cell_index: int, slot: int) -> Vector4:
	var h: int = _hash(cell_index, slot, SALT_LOOK)
	return Vector4(
			float(h & 0xFF) / 256.0 * TAU,
			float((h >> 8) & 0xFF) / 255.0,
			float((h >> 16) & 0xFF) / 256.0,
			float((h >> 24) & 0xFF) / 255.0)


## Which trash type sits in a slot (fixed for the whole game).
func slot_type(cell_index: int, slot: int) -> int:
	if cell_index == _lucky_cell and slot == _lucky_slot:
		return _jackpot_type()
	var o: int = type_override[cell_index * SLOTS + slot]
	if o != NO_OVERRIDE:
		return o # a piece that was shoved here keeps its own type
	var mix: int = type_mix[cell_index]
	var u: float = _unit(_hash(cell_index, slot, SALT_TYPE))
	var share: float = _cache_share if (mix & CACHE_FLAG) != 0 else _dominant_share
	if u < share:
		return mix & TYPE_MASK
	return _pick(_mix_cdf, (u - share) / maxf(1.0 - share, 1e-6))


## How many pieces of one type are still floating (slow: tests and tools only).
func count_type(type_index: int) -> int:
	var total: int = 0
	for i: int in size * size:
		var c: int = count[i]
		if c == 0:
			continue
		var bits: int = alive[i]
		for slot: int in SLOTS:
			if (bits >> slot) & 1 == 1 and slot_type(i, slot) == type_index:
				total += 1
	return total


# =============================================================================
# Picking (which piece is under the mouse?)
# =============================================================================

## Finds the floating piece closest to a mouse ray.
## Returns Vector2i(cell index, slot), or Vector2i(-1, -1) if nothing is hit.
## Only pieces within `reach_radius` meters (flat distance) of the line from
## (reach_segment.x, .y) to (reach_segment.z, .w) count: the reach zone around
## the hull (see HullShape). A circle is a line whose two ends are the same point.
## t: the wave clock, so we look where the water actually is right now.
func pick(ray_from: Vector3, ray_dir: Vector3, t: float, reach_segment: Vector4, reach_radius: float,
		search_cells: int = 1) -> Vector2i:
	var hit: Vector3 = ray_water_hit(ray_from, ray_dir, t)
	if hit == Vector3.INF:
		return Vector2i(-1, -1)
	# Pieces close together move together: one wave sample serves them all.
	var disp: Vector3 = WaveMath.displacement(hit.x, hit.z, t)
	var rest_hit := Vector2(hit.x - disp.x, hit.z - disp.z)
	var center_cell: Vector2i = world_to_cell(rest_hit.x, rest_hit.y)
	var best := Vector2i(-1, -1)
	var best_score: float = 1.0
	var reach2: float = reach_radius * reach_radius
	var seg_a := Vector2(reach_segment.x, reach_segment.y)
	var seg_ab := Vector2(reach_segment.z, reach_segment.w) - seg_a
	var seg_len2: float = maxf(seg_ab.length_squared(), 1e-9)
	for dz: int in range(-search_cells, search_cells + 1):
		for dx: int in range(-search_cells, search_cells + 1):
			var cell := Vector2i(center_cell.x + dx, center_cell.y + dz)
			if not in_bounds(cell):
				continue
			var ci: int = index_of(cell)
			var bits: int = alive[ci]
			if bits == 0:
				continue
			for slot: int in SLOTS:
				if (bits >> slot) & 1 == 0:
					continue
				var p2: Vector2 = slot_position(ci, slot)
				var on_line: float = clampf((p2 - seg_a).dot(seg_ab) / seg_len2, 0.0, 1.0)
				if p2.distance_squared_to(seg_a + seg_ab * on_line) > reach2:
					continue
				var ty: int = slot_type(ci, slot)
				var tt: TrashType = types[ty]
				var look: Vector4 = slot_look(ci, slot)
				var sc: float = lerpf(tt.scale_range.x, tt.scale_range.y, look.y)
				var p := Vector3(p2.x + disp.x, disp.y + tt.waterline_offset + tt.pick_height * sc, p2.y + disp.z)
				var v: Vector3 = p - ray_from
				var along: float = v.dot(ray_dir)
				if along <= 0.0:
					continue
				var off: float = (v - ray_dir * along).length()
				var score: float = off / maxf(tt.pick_radius * sc, 0.01)
				if score < best_score:
					best_score = score
					best = Vector2i(ci, slot)
	return best


## Where a ray meets the wavy water surface (Vector3.INF if it points up).
func ray_water_hit(ray_from: Vector3, ray_dir: Vector3, t: float) -> Vector3:
	if ray_dir.y > -1e-4:
		return Vector3.INF
	var h: float = 0.0
	var hit := Vector3.ZERO
	for _i: int in 3:
		var dist: float = (h - ray_from.y) / ray_dir.y
		hit = ray_from + ray_dir * dist
		h = WaveMath.height_at(hit.x, hit.z, t)
	return hit


# =============================================================================
# Area grabs (nets, cranes, magnets, the vacuum: Phase 3)
# =============================================================================

## A bit for every metal trash type (for the magnet).
func metal_mask() -> int:
	var mask: int = 0
	for i: int in types.size():
		if types[i].is_metal:
			mask |= 1 << i
	return mask


## Finds live pieces within `radius` meters (flat) of the line from
## (seg.x, seg.y) to (seg.z, seg.w): a circle when both ends are the same point.
## Closest first, at most `max_pieces`, only types whose bit is set in
## `type_mask` (-1 = every type). Fills `out` with (cell index, slot) pairs
## and returns how many it found. Nothing is removed.
func gather_capsule(seg: Vector4, radius: float, max_pieces: int, type_mask: int,
		out: Array[Vector2i]) -> int:
	return _gather(seg, radius, Vector4.ZERO, max_pieces, type_mask, out, false)


## Same, but in a cone: from `apex` (world X/Z) toward `dir` (normalized),
## up to `length` meters, at most `half_angle` (radians) off to either side.
func gather_cone(apex: Vector2, dir: Vector2, length: float, half_angle: float, max_pieces: int,
		type_mask: int, out: Array[Vector2i]) -> int:
	return _gather(Vector4(apex.x, apex.y, apex.x, apex.y), length,
			Vector4(dir.x, dir.y, cos(half_angle), 1.0), max_pieces, type_mask, out, false)


## Is there at least one piece in this circle / capsule? (Cheap: stops at the
## first one. The crosshair asks this a few times a second.)
func has_any_capsule(seg: Vector4, radius: float, type_mask: int) -> bool:
	return _gather(seg, radius, Vector4.ZERO, 1, type_mask, _probe, true) > 0


## Same for a cone.
func has_any_cone(apex: Vector2, dir: Vector2, length: float, half_angle: float, type_mask: int) -> bool:
	return _gather(Vector4(apex.x, apex.y, apex.x, apex.y), length,
			Vector4(dir.x, dir.y, cos(half_angle), 1.0), 1, type_mask, _probe, true) > 0


## Roughly how many pieces float within `radius` meters of a spot (it counts
## whole cells, so it's cheap). Used to find the thickest clump nearby.
func count_near(x: float, z: float, radius: float) -> int:
	var lo: Vector2i = world_to_cell(x - radius, z - radius).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var hi: Vector2i = world_to_cell(x + radius, z + radius).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var n: int = 0
	var r2: float = radius * radius
	for cz: int in range(lo.y, hi.y + 1):
		for cx: int in range(lo.x, hi.x + 1):
			var c: Vector2 = cell_center(Vector2i(cx, cz))
			if (c.x - x) * (c.x - x) + (c.y - z) * (c.y - z) <= r2:
				n += count[cz * size + cx]
	return n


var _probe: Array[Vector2i] = []


func _gather(seg: Vector4, radius: float, cone: Vector4, max_pieces: int, type_mask: int,
		out: Array[Vector2i], any_only: bool) -> int:
	out.clear()
	if max_pieces <= 0 or radius <= 0.0:
		return 0
	var a := Vector2(seg.x, seg.y)
	var b := Vector2(seg.z, seg.w)
	var lo: Vector2i = world_to_cell(minf(a.x, b.x) - radius, minf(a.y, b.y) - radius)
	var hi: Vector2i = world_to_cell(maxf(a.x, b.x) + radius, maxf(a.y, b.y) + radius)
	lo = lo.clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	hi = hi.clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var keys := PackedInt64Array()
	# A cell can only hold a match if its middle is this close to the shape.
	var cell_slack: float = cell_size * 0.71
	var cone_cos: float = cos(acos(clampf(cone.z, -1.0, 1.0)) + 0.6)
	for z: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var i: int = z * size + x
			if count[i] == 0:
				continue
			var cc: Vector2 = cell_center(Vector2i(x, z))
			var cd: float = HullShape.distance_to_segment(cc, seg)
			if cd > radius + cell_slack:
				continue
			if cone.w > 0.5 and cd > cell_slack * 2.0 and ((cc - a) / cd).dot(Vector2(cone.x, cone.y)) < cone_cos:
				continue
			var bits: int = alive[i]
			for slot: int in SLOTS:
				if (bits >> slot) & 1 == 0:
					continue
				if type_mask != -1 and (type_mask >> slot_type(i, slot)) & 1 == 0:
					continue
				var p: Vector2 = slot_position(i, slot)
				var d: float = HullShape.distance_to_segment(p, seg)
				if d > radius:
					continue
				if cone.w > 0.5 and d > 1e-4:
					var along: float = ((p - a) / d).dot(Vector2(cone.x, cone.y))
					if along < cone.z:
						continue
				if any_only:
					out.append(Vector2i(i, slot))
					return 1
				# Sort key: distance (mm), then cell, then slot.
				keys.append((int(d * 1000.0) << 26) | (i << 5) | slot)
	keys.sort()
	var n: int = mini(keys.size(), max_pieces)
	for k: int in n:
		var key: int = keys[k]
		out.append(Vector2i((key >> 5) & 0x1FFFFF, key & 31))
	return n


# =============================================================================
# Big clears (Phase 5: the Whirlpool Generator, the laser, the booms, sonar)
# =============================================================================
# Big tools work a whole cell (1 m square) at a time instead of testing every
# piece: much cheaper, and at their size nobody can tell the difference.

## Cells that still hold trash and whose middle is within `radius` of `center`
## (plus half a cell, so the edge isn't ragged), nearest first. Fills `out`
## with cell indices and returns how many.
func cells_in_circle(center: Vector2, radius: float, out: PackedInt32Array) -> int:
	return _cells_in(center, Vector2.ZERO, radius, -2.0, out)


## Same for a cone: from `apex` (world X/Z) toward `dir` (normalized), up to
## `length` m and `half_angle` radians to either side. Nearest the apex first.
func cells_in_cone(apex: Vector2, dir: Vector2, length: float, half_angle: float,
		out: PackedInt32Array) -> int:
	return _cells_in(apex, dir, length, cos(half_angle), out)


func _cells_in(center: Vector2, dir: Vector2, radius: float, cone_cos: float, out: PackedInt32Array) -> int:
	out.clear()
	if radius <= 0.0:
		return 0
	var lo: Vector2i = world_to_cell(center.x - radius, center.y - radius).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var hi: Vector2i = world_to_cell(center.x + radius, center.y + radius).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var reach: float = radius + cell_size * 0.71
	var keys := PackedInt64Array()
	for z: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var i: int = z * size + x
			if count[i] == 0:
				continue
			var off: Vector2 = cell_center(Vector2i(x, z)) - center
			var d: float = off.length()
			if d > reach:
				continue
			if cone_cos > -1.5 and d > cell_size * 0.71 and (off / d).dot(dir) < cone_cos:
				continue
			keys.append((int(d * 1024.0) << 32) | i)
	keys.sort()
	for key: int in keys:
		out.append(key & MASK32)
	return out.size()


## Takes the pieces of cell `i` that float within `radius` of `center` (every
## piece when the whole cell is inside: pass INF to empty the cell), at most
## `limit`. Each one's type is appended to `out_types` (and its slot key,
## cell x 32 + slot, to `out_keys`, for effects). Returns how many.
func take_from_cell(i: int, center: Vector2, radius: float, limit: int, out_types: PackedInt32Array,
		out_keys: PackedInt32Array = PackedInt32Array()) -> int:
	if i < 0 or i >= count.size() or limit <= 0:
		return 0
	var bits: int = alive[i]
	if bits == 0:
		return 0
	var whole: bool = radius == INF or cell_center(cell_of_index(i)).distance_to(center) + cell_size * 0.71 <= radius
	var r2: float = radius * radius
	var taken: int = 0
	for slot: int in SLOTS:
		if (bits >> slot) & 1 == 0:
			continue
		if not whole and slot_position(i, slot).distance_squared_to(center) > r2:
			continue
		var ty: int = remove_piece(i, slot)
		if ty < 0:
			continue
		out_types.append(ty)
		out_keys.append(i * SLOTS + slot)
		taken += 1
		if taken >= limit:
			break
	return taken


## Find a live cell for the pilot. Start with the chunk under the aim point,
## then widen the search only as necessary. No list of pieces or distance sort:
## a drone may empty the destination several times in one second.
## Pass skip_cell to check what's beyond a single obstruction.
func nearest_trash(aim: Vector2, local_radius: float, skip_cell: int = -1) -> Vector2:
	if remaining == 0:
		return Vector2.INF
	# Work in grid coordinates, with integers at cell centres.
	var p: Vector2 = (aim - origin) / cell_size - Vector2.ONE * 0.5
	var last := Vector2i(size - 1, size - 1)
	var center: Vector2i = Vector2i(p.round()).clamp(Vector2i.ZERO, last)
	var start: int = chunk_of_index(index_of(center))
	var best: int = _closest_in_chunk(start, p, INF, skip_cell)
	var limit: float = p.distance_squared_to(Vector2(cell_of_index(best))) if best >= 0 else INF
	var radius: float = minf(local_radius / cell_size, ceilf(sqrt(limit)))
	for pass_index: int in 2:
		var lo := Vector2i.ZERO
		var hi: Vector2i = last
		if pass_index == 0:
			lo = Vector2i((p - Vector2.ONE * radius).floor()).clamp(Vector2i.ZERO, last)
			hi = Vector2i((p + Vector2.ONE * radius).ceil()).clamp(Vector2i.ZERO, last)
		for cz: int in range(lo.y / chunk_size, hi.y / chunk_size + 1):
			for cx: int in range(lo.x / chunk_size, hi.x / chunk_size + 1):
				var chunk: int = cz * chunks_per_side + cx
				if chunk == start or chunk_counts[chunk] == 0:
					continue
				var candidate: int = _closest_in_chunk(chunk, p, limit, skip_cell)
				if candidate >= 0:
					best = candidate
					limit = p.distance_squared_to(Vector2(cell_of_index(best)))
		# A chunk can straddle the search boundary. Only stop once we know
		# the next unvisited chunk couldn't possibly have a closer cell.
		if limit <= radius * radius or (lo == Vector2i.ZERO and hi == last):
			break
	return cell_center(cell_of_index(best)) if best >= 0 else Vector2.INF


func _closest_in_chunk(chunk: int, p: Vector2, limit: float, skip_cell: int) -> int:
	if chunk_counts[chunk] == 0:
		return -1
	var rect: Rect2i = chunk_rect(chunk)
	var nearest: Vector2 = p.clamp(Vector2(rect.position), Vector2(rect.end - Vector2i.ONE))
	if p.distance_squared_to(nearest) >= limit:
		return -1
	var best: int = -1
	for z: int in range(rect.position.y, rect.end.y):
		var dz2: float = (p.y - z) * (p.y - z)
		if dz2 >= limit:
			continue
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = z * size + x
			if i == skip_cell or count[i] == 0:
				continue
			var dist2: float = dz2 + (p.x - x) * (p.x - x)
			if dist2 < limit:
				best = i
				limit = dist2
	return best


## Sonar needs the closest real slot, not just the closest cell centre.
## Start with a known occupied cell. Even its farthest corner sets an
## upper bound, so most chunks (and then most cells) need no slot checks.
func nearest_piece(aim: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var first: Vector2 = nearest_trash(aim, chunk_size * cell_size)
	if not first.is_finite():
		return best
	var half_cell: Vector2 = Vector2.ONE * (0.5 * cell_size)
	var limit: float = aim.distance_to(first) + half_cell.length()
	var limit2: float = limit * limit
	for chunk: int in chunk_counts.size():
		if chunk_counts[chunk] == 0:
			continue
		var rect: Rect2i = chunk_rect(chunk)
		var lo: Vector2 = origin + Vector2(rect.position) * cell_size
		var hi: Vector2 = origin + Vector2(rect.end) * cell_size
		if aim.distance_squared_to(aim.clamp(lo, hi)) > limit2:
			continue
		for z: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var i: int = z * size + x
				if count[i] == 0:
					continue
				var center: Vector2 = cell_center(Vector2i(x, z))
				if aim.distance_squared_to(aim.clamp(center - half_cell, center + half_cell)) > limit2:
					continue
				var bits: int = alive[i]
				for slot: int in SLOTS:
					if (bits >> slot) & 1 == 0:
						continue
					var dist2: float = aim.distance_squared_to(slot_position(i, slot))
					if dist2 < limit2:
						limit2 = dist2
						best = Vector2i(i, slot)
	return best


## The biggest clumps of trash left (the Sonar Ping): for each 16 x 16 m
## chunk that still holds at least `min_pieces`, the middle of its trash
## (x, z) and its piece count (y). Biggest first, at most `max_count`.
func clumps(max_count: int, min_pieces: int) -> PackedVector3Array:
	var keys := PackedInt64Array()
	for c: int in chunk_counts.size():
		var n: int = chunk_counts[c]
		if n > 0 and n >= min_pieces:
			keys.append((n << 24) | c)
	keys.sort()
	keys.reverse()
	var out := PackedVector3Array()
	for k: int in mini(keys.size(), max_count):
		var rect: Rect2i = chunk_rect(keys[k] & 0xFFFFFF)
		var sum := Vector2.ZERO
		var total: int = 0
		for z: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				var n2: int = count[z * size + x]
				if n2 > 0:
					sum += cell_center(Vector2i(x, z)) * float(n2)
					total += n2
		if total > 0:
			out.append(Vector3(sum.x / float(total), float(total), sum.y / float(total)))
	return out


## Lists the pieces still floating in chunk `chunk` (slot keys: cell index x
## 32 + slot), appending to `out`, at most until `out` holds `limit`.
## Light pillars walk the chunks a few at a time with this.
func list_chunk_pieces(chunk: int, out: PackedInt32Array, limit: int) -> void:
	if chunk < 0 or chunk >= chunk_counts.size() or chunk_counts[chunk] == 0:
		return
	var rect: Rect2i = chunk_rect(chunk)
	for z: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = z * size + x
			var bits: int = alive[i]
			if bits == 0:
				continue
			for slot: int in SLOTS:
				if (bits >> slot) & 1 == 1:
					if out.size() >= limit:
						return
					out.append(i * SLOTS + slot)


## World position (rest X/Z, water line Y = 0) of a slot's piece, for effects.
## The cell a slot key (cell index * 32 + slot) belongs to.
func cell_index_of_key(key: int) -> int:
	@warning_ignore("integer_division")
	return key / SLOTS


func slot_world_position(cell_index: int, slot: int) -> Vector3:
	var p: Vector2 = slot_position(cell_index, slot)
	return Vector3(p.x, 0.0, p.y)


# =============================================================================
# Changing the field
# =============================================================================

## Takes one piece out of the ocean. Returns its type index, or -1 if that
## slot was already empty.
func remove_piece(cell_index: int, slot: int) -> int:
	if cell_index < 0 or cell_index >= count.size() or slot < 0 or slot >= SLOTS:
		return -1
	if not is_slot_alive(cell_index, slot):
		return -1
	var ty: int = slot_type(cell_index, slot)
	alive[cell_index] = _clear_bit(alive[cell_index], slot)
	type_override[cell_index * SLOTS + slot] = NO_OVERRIDE
	var c: int = count[cell_index] - 1
	count[cell_index] = c
	remaining -= 1
	removed += 1
	chunk_counts[chunk_of_index(cell_index)] -= 1
	if c == 0:
		trash_cells -= 1
		# Fresh clean water: the renderer counts this up to CLEAN_AGE_SETTLED
		# while the cell fades from murky to blue.
		clean_age[cell_index] = 0
		newly_cleaned.append(cell_index)
	pending_removed.append(cell_index * SLOTS + slot)
	pending_removed_types.append(ty)
	_mark_dirty(cell_index % size, cell_index / size)
	return ty


## Cleans the water around a point, closest cells first, until `max_pieces`
## pieces are gone or nothing is left within `max_radius` meters (cheats and
## tests; later, big tools). Returns how many pieces were removed.
func clear_nearest(center: Vector2, max_pieces: int, max_radius: float) -> int:
	var c: Vector2i = world_to_cell(center.x, center.y)
	var r: int = ceili(max_radius / cell_size)
	var order := PackedInt64Array()
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell := Vector2i(c.x + dx, c.y + dz)
			if not in_bounds(cell):
				continue
			var i: int = index_of(cell)
			if count[i] == 0:
				continue
			var d: float = cell_center(cell).distance_to(center)
			if d > max_radius:
				continue
			order.append((int(d * 1024.0) << 32) | i)
	order.sort()
	var removed_now: int = 0
	for key: int in order:
		var i: int = key & MASK32
		var bits: int = alive[i]
		for slot: int in SLOTS:
			if removed_now >= max_pieces:
				return removed_now
			if (bits >> slot) & 1 == 1 and remove_piece(i, slot) >= 0:
				removed_now += 1
	return removed_now


## Moves one piece from cell `i` (slot `slot`) into a free slot of cell `j`.
## It keeps its type (and stays the Lucky Duck if it was). Nothing is cleaned:
## the totals and % cleaned don't change. Returns the new slot, or -1.
func move_piece(i: int, slot: int, j: int) -> int:
	if i == j or not is_slot_alive(i, slot) or count[j] >= SLOTS:
		return -1
	var to: int = _lowest_zero(alive[j])
	if to < 0:
		return -1
	var ty: int = slot_type(i, slot)
	var lucky: bool = i == _lucky_cell and slot == _lucky_slot
	# Out of cell i...
	alive[i] = _clear_bit(alive[i], slot)
	type_override[i * SLOTS + slot] = NO_OVERRIDE
	var ci: int = count[i] - 1
	count[i] = ci
	chunk_counts[chunk_of_index(i)] -= 1
	if ci == 0:
		trash_cells -= 1
		clean_age[i] = 0
		quietly_emptied.append(i)
	# ...into cell j, as the same piece.
	alive[j] = _set_bit(alive[j], to)
	if lucky:
		_lucky_cell = j
		_lucky_slot = to
		type_override[j * SLOTS + to] = NO_OVERRIDE
	else:
		type_override[j * SLOTS + to] = ty
	if count[j] == 0:
		trash_cells += 1
	count[j] += 1
	chunk_counts[chunk_of_index(j)] += 1
	pending_removed.append(i * SLOTS + slot)
	pending_removed_types.append(ty)
	pending_added.append(j * SLOTS + to)
	pending_added_types.append(ty)
	pending_moves.append(i * SLOTS + slot)
	pending_moves.append(j * SLOTS + to)
	_mark_dirty(i % size, i / size)
	_mark_dirty(j % size, j / size)
	return to


## Chat sabotage (Phase 8): drops a brand-new piece of type `ty` into cell
## `j`. The ocean now holds more trash (total_trash grows), so % cleaned ticks
## backwards. Returns its slot, or -1 if the cell is full.
func add_piece(j: int, ty: int) -> int:
	if j < 0 or j >= count.size() or count[j] >= SLOTS:
		return -1
	var to: int = _lowest_zero(alive[j])
	if to < 0:
		return -1
	alive[j] = _set_bit(alive[j], to)
	type_override[j * SLOTS + to] = ty
	if count[j] == 0:
		trash_cells += 1
	count[j] += 1
	chunk_counts[chunk_of_index(j)] += 1
	total_trash += 1
	remaining += 1
	pending_added.append(j * SLOTS + to)
	pending_added_types.append(ty)
	# Keeps pending_moves in step with pending_added: -1 = it came from the sky.
	pending_moves.append(-1)
	pending_moves.append(j * SLOTS + to)
	_mark_dirty(j % size, j / size)
	return to


## Ploughing: moves every piece of cell `i` out along `side` (a unit direction
## on the water) into the first cells with room whose centre is at least
## `keep_out` from the line `hull` (x0, z0, x1, z1), looking up to `max_cells`
## cells away. Pieces that find no room stay. Returns how many moved.
## It spreads them thinly first: no more than `soft_max` pieces to a cell, so a
## boat doesn't build a wall it can't push through itself. Only when that runs
## out of room does it pile them up.
func shove_cell(i: int, side: Vector2, hull: Vector4, keep_out: float, max_cells: int, soft_max: int = SLOTS) -> int:
	if alive[i] == 0:
		return 0
	var spread: int = 0
	if soft_max < SLOTS:
		spread = _shove(i, side, hull, keep_out, max_cells, soft_max)
		if alive[i] == 0:
			return spread
	return spread + _shove(i, side, hull, keep_out, max_cells, SLOTS)


## One round of shove_cell: fills each cell it finds up to `fill_to` pieces.
func _shove(i: int, side: Vector2, hull: Vector4, keep_out: float, max_cells: int, fill_to: int) -> int:
	var from: Vector2 = cell_center(cell_of_index(i))
	var moved: int = 0
	var last: int = -1
	for step: int in range(1, max_cells + 1):
		var spot: Vector2 = from + side * (float(step) * cell_size)
		var cell: Vector2i = world_to_cell(spot.x, spot.y)
		if not in_bounds(cell):
			break
		var j: int = index_of(cell)
		if j == i or j == last or count[j] >= fill_to:
			continue
		last = j
		if HullShape.distance_to_segment(cell_center(cell), hull) < keep_out:
			continue
		while alive[i] != 0 and count[j] < fill_to:
			if move_piece(i, _lowest_one(alive[i]), j) < 0:
				break
			moved += 1
		if alive[i] == 0:
			break
	return moved


# =============================================================================
# Phase 9 SaveCodec compatibility (native saves use VoyageSave)
# =============================================================================

## A copy of everything that has changed since generate(): which pieces are
## left, and which ones were moved or dropped. (The layout itself comes back
## from the seed.) Quick: SaveCodec does the slow shrinking on another thread.
func snapshot() -> Dictionary:
	return {
		"size": size, "seed": field_seed, "total": total_trash, "removed": removed,
		"lucky_cell": _lucky_cell, "lucky_slot": _lucky_slot,
		"alive": alive.duplicate(), "types": type_override.duplicate(),
	}


## Puts a saved ocean back. Call it right after generate() with the same size
## and seed; "types" is the short list from SaveCodec.sparse_encode. Returns
## false (and changes nothing) if the data doesn't fit this ocean.
func restore(d: Dictionary) -> bool:
	var saved_alive: Variant = d.get("alive")
	var n: int = size * size
	if not (saved_alive is PackedInt32Array):
		return false
	var next_alive: PackedInt32Array = saved_alive
	if next_alive.size() != n:
		return false
	alive = next_alive.duplicate()
	# (A type this version doesn't know goes back to the slot's own type.)
	type_override = SaveCodec.sparse_decode(SaveCodec.part(d, "types"), n * SLOTS, NO_OVERRIDE, types.size())
	chunk_counts.fill(0)
	remaining = 0
	trash_cells = 0
	for i: int in n:
		var bits: int = alive[i]
		if bits == 0:
			count[i] = 0
			clean_age[i] = CLEAN_AGE_SETTLED
			continue
		# Count the 32 on/off bits (the classic "add neighbours" trick).
		var v: int = bits & MASK32
		v = v - ((v >> 1) & 0x55555555)
		v = (v & 0x33333333) + ((v >> 2) & 0x33333333)
		v = (v + (v >> 4)) & 0x0F0F0F0F
		var c: int = ((v * 0x01010101) >> 24) & 0xFF
		count[i] = c
		clean_age[i] = 0
		remaining += c
		trash_cells += 1
		chunk_counts[chunk_of_index(i)] += c
	removed = maxi(SaveCodec.whole(d, "removed", total_trash - remaining), 0)
	total_trash = remaining + removed
	_lucky_cell = SaveCodec.whole(d, "lucky_cell", -1)
	_lucky_slot = SaveCodec.whole(d, "lucky_slot", -1)
	clear_dirty()
	return true


## Called by the renderer once it has caught up with all changes.
func clear_dirty() -> void:
	pending_removed.clear()
	pending_removed_types.clear()
	pending_added.clear()
	pending_added_types.clear()
	pending_moves.clear()
	quietly_emptied.clear()
	newly_cleaned.clear()
	dirty_rect = Rect2i()


func _mark_dirty(x: int, z: int) -> void:
	var r := Rect2i(x, z, 1, 1)
	dirty_rect = r if dirty_rect.size == Vector2i.ZERO else dirty_rect.merge(r)


# =============================================================================
# Small helpers
# =============================================================================

## A fast integer hash of (a, b, salt) mixed with the field seed (0 .. 2^32-1).
## Multipliers stay below 2^31 so the 64-bit math can never overflow.
func _hash(a: int, b: int, salt: int) -> int:
	var x: int = (a * 0x45d9f3b + b * 0x119de1f3 + salt * 0x3f1c6a5b + field_seed) & MASK32
	x ^= x >> 16
	x = (x * 0x7feb352d) & MASK32
	x ^= x >> 15
	x = (x * 0x46ca68b5) & MASK32
	x ^= x >> 16
	return x


## Hash -> 0..1 (never quite 1).
## Builds the spot order (see _spot_order). Runs once when the game starts.
static func _make_spot_order() -> PackedByteArray:
	var order := PackedByteArray()
	var used := PackedByteArray()
	used.resize(SLOT_SPOTS)
	used.fill(0)
	var best_spot: int = 0
	for _n: int in SLOT_SPOTS:
		order.append(best_spot)
		used[best_spot] = 1
		# Next: the free spot whose nearest used spot is farthest away.
		var best_d: int = -1
		for s: int in SLOT_SPOTS:
			if used[s] == 1:
				continue
			var nearest: int = 1 << 20
			for o: int in order:
				var dx: int = absi(s % SLOT_GRID - o % SLOT_GRID)
				var dz: int = absi(s / SLOT_GRID - o / SLOT_GRID)
				dx = mini(dx, SLOT_GRID - dx)
				dz = mini(dz, SLOT_GRID - dz)
				nearest = mini(nearest, dx * dx + dz * dz)
			# Ties go to a scrambled spot (not always the top-left one).
			var score: int = nearest * 64 + (s * 23 + 7) % 37
			if score > best_d:
				best_d = score
				best_spot = s
	return order


static func _unit(h: int) -> float:
	return float(h & 0xFFFFFF) / 16777216.0


## A number with the lowest `n` bits set (n = 0..32), stored safely as 32 bits.
static func _low_bits(n: int) -> int:
	if n >= 32:
		return -1 # all 32 bits set
	return (1 << n) - 1


static func _set_bit(bits: int, slot: int) -> int:
	var v: int = (bits & MASK32) | (1 << slot)
	return v - 0x100000000 if v >= 0x80000000 else v


## The lowest set bit (a living slot), or -1.
static func _lowest_one(bits: int) -> int:
	var v: int = bits & MASK32
	for s: int in 32:
		if (v >> s) & 1 == 1:
			return s
	return -1


## The lowest clear bit (a free slot), or -1.
static func _lowest_zero(bits: int) -> int:
	var v: int = bits & MASK32
	for s: int in 32:
		if (v >> s) & 1 == 0:
			return s
	return -1


static func _clear_bit(bits: int, slot: int) -> int:

	var v: int = (bits & MASK32) & ~(1 << slot)
	return v - 0x100000000 if v >= 0x80000000 else v


## A step size that visits every index of an n-long list exactly once.
static func _coprime_stride(n: int) -> int:
	var s: int = int(float(n) * 0.6180339) | 1
	while _gcd(s, n) != 1:
		s += 2
	return s


static func _gcd(a: int, b: int) -> int:
	var x: int = a
	var y: int = b
	while y != 0:
		var tmp: int = x % y
		x = y
		y = tmp
	return x
